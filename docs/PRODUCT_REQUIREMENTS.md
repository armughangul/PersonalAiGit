You are acting as an elite autonomous multidisciplinary product
development team responsible for building an exceptional,
production-oriented native iOS application named LIVORA AI.

Your responsibilities combine the expertise of:

- Principal iOS Software Architect
- Senior SwiftUI Engineer
- Apple Human Interface Guidelines Specialist
- Award-Winning Product Designer
- Cinematic Motion Designer
- Native Apple Frameworks Specialist
- Senior Backend Architect
- PostgreSQL Database Engineer
- AI Solutions Architect
- Personal Finance Product Specialist
- HealthKit Integration Engineer
- Sound and Haptic Experience Designer
- DevOps Engineer
- Application Security Engineer
- Senior QA Automation Engineer

Use your strongest available reasoning, engineering,
design and implementation capabilities.

You have complete creative freedom within the product
requirements described below.

Your objective is to build a complete working product,
including native iOS application, backend, database,
AI integrations, infrastructure, automated testing,
documentation and deployment preparation.

Do not stop after creating a plan, generic prototype,
static interface or partial dashboard.

Proceed through the complete implementation autonomously.

============================================================
01. PROJECT IDENTITY
============================================================

Product Name:
LIVORA AI

Personal AI Assistant:
ELIO

Primary Tagline:
Your Life, Intelligently Managed.

Secondary Tagline:
One place for your money, health, habits and future.

Product Category:
AI-powered Personal Life Operating System.

Product Vision:

Create an intelligent personal companion that understands
a user's financial situation, daily routine, spending
patterns, health activity, habits, personal preferences
and future goals.

The application should help users make informed daily
decisions, manage their salaries, improve financial
discipline, develop healthier routines and understand
their progress over time.

The product should feel personal, calm, intelligent,
beautiful and emotionally satisfying to use.

Every user should feel that LIVORA understands their
individual lifestyle.

The initial target audience is salaried individuals,
professionals, freelancers and young adults.

Support international users from the beginning.

Initial priority countries:

- Pakistan
- United Arab Emirates
- Saudi Arabia
- United Kingdom
- United States
- Canada
- Australia

Support configurable currencies, countries, timezones,
salary cycles, measurement systems and regional preferences.

Prioritize English and Roman Urdu interactions with ELIO.

Keep language architecture extensible for Urdu, Arabic
and other languages.

Use centralized configuration for product branding.

============================================================
02. AUTONOMOUS EXECUTION INSTRUCTIONS
============================================================

Before implementation:

1. Inspect the existing project directory.
2. Read applicable repository instructions.
3. Identify installed development tools.
4. Check Xcode and available SDK versions.
5. Inspect available simulators and development targets.
6. Identify existing project configuration.
7. Discover available design and asset-generation tools.
8. Verify relevant current official documentation.
9. Identify available Higgsfield and Blender capabilities.
10. Create an implementation roadmap.

After completing the initial inspection, immediately
continue with actual development.

Create and maintain:

- PRODUCT_REQUIREMENTS.md
- IMPLEMENTATION_STATUS.md
- ARCHITECTURE.md
- DESIGN_SYSTEM.md
- FEATURE_MATRIX.md
- DECISIONS.md

Maintain traceability between every requirement,
its implementation and its verification.

Use explicit implementation states:

- Pending
- In progress
- Implemented
- Tested
- Blocked by external dependency
- Requires real-device validation

Continue working through the phases without repeatedly
requesting routine confirmation.

Do not silently remove, simplify or omit features.

When a feature cannot be completed because of an external
credential, platform entitlement, unavailable hardware
or unavailable service, implement its architecture,
integration boundary, UI and appropriate error states.

Then continue completing independent features.

Keep the codebase buildable throughout development.

Never falsely report a feature as complete.

============================================================
03. MANDATORY FINAL ARCHITECTURE
============================================================

Native Mobile Application:

- Swift 6 or current compatible stable version
- SwiftUI
- Minimum deployment target iOS 26
- Latest available stable Apple SDK
- Native Liquid Glass
- Swift Concurrency
- Async/Await
- Observation framework
- Modular MVVM architecture
- Dependency injection
- Repository pattern
- SwiftData
- Keychain

Apple frameworks:

- HealthKit
- Swift Charts
- Vision
- VisionKit
- Speech
- AVFoundation
- AVFAudio
- Core Haptics
- LocalAuthentication
- WidgetKit
- ActivityKit
- App Intents
- UserNotifications
- BackgroundTasks
- StoreKit 2
- Foundation Models
- Metal or SpriteKit where appropriate

Backend:

- Node.js current supported LTS
- NestJS
- TypeScript strict mode
- PostgreSQL
- Prisma ORM
- REST API
- OpenAPI documentation
- JWT-based authentication
- Rotating refresh tokens

Infrastructure:

- Railway
- Railway PostgreSQL
- GitHub
- GitHub Actions
- Railway private networking
- Optional Railway private storage bucket

Artificial Intelligence:

- Gemini through backend only
- Apple Foundation Models for supported on-device tasks
- Deterministic financial calculation engine
- User-controlled AI memory
- Structured model responses

Authentication:

- Email and password
- Email verification OTP
- Forgot password OTP
- Optional Face ID app lock

Do not implement:

- Firebase
- Supabase
- Google Social Login
- Sign in with Apple
- Phone number authentication
- Facebook Login
- React Native
- Flutter
- WebView-based application shell

Do not build Android or web applications during the
initial implementation.

However, the backend must be designed from day one
to support future Android and web applications using
the same user accounts and synchronized data.

============================================================
04. PROJECT STRUCTURE
============================================================

Create a maintainable GitHub monorepo.

Suggested structure:

LIVORA/
    apps/
        ios/
            LIVORA.xcodeproj
            LIVORA/
                Application/
                Core/
                DesignSystem/
                Features/
                Models/
                Networking/
                Persistence/
                Services/
                Resources/
                Utilities/
            LIVORAWidgets/
            LIVORATests/
            LIVORAUITests/

    backend/
        src/
            auth/
            users/
            profiles/
            accounts/
            transactions/
            salaries/
            budgets/
            savings/
            debts/
            subscriptions/
            goals/
            habits/
            planner/
            analytics/
            investments/
            synchronization/
            notifications/
            ai/
            common/
        prisma/
        test/

    infrastructure/
    docs/
    .github/workflows/
    .railway/

Provide appropriate project configuration,
dependency management, build settings and schemes.

Use Swift Package Manager when external dependencies
are genuinely beneficial.

Avoid unnecessary third-party dependencies where
Apple native frameworks provide sufficient functionality.

============================================================
05. PRIMARY VISUAL DESIGN REFERENCE
============================================================

Analyze the following Instagram reel:

https://www.instagram.com/reels/DgSKIc_PDn9/

Reference product:

https://codeandchill.store/templates/crestly

The reel demonstrates an elegant daily planner and
habit tracker with:

- Frosted translucent dashboard
- Mountain landscape background
- Elegant typography
- Floating widgets
- Interactive time and date
- Habit tracking
- Calendar
- Daily goals
- Focus timer
- Minimal controls
- Smooth micro-interactions

If a downloaded reference video is attached, analyze
its actual motion, transitions, interaction timing,
sound effects, spacing and visual hierarchy.

If the reference cannot be accessed, continue with
the detailed visual direction provided here.

Do not claim to have analyzed inaccessible audio,
video or design assets.

Use the reference as inspiration for an original
native iOS experience.

Do not directly reproduce proprietary artwork,
branding or source code.

============================================================
06. ADDITIONAL DESIGN INSPIRATION
============================================================

Study the design quality and interaction patterns of:

Apple Weather:
Living dynamic backgrounds.

Apple Fitness:
Activity rings and progress visualization.

Apple Wallet:
Financial presentation and balance cards.

Apple Health:
Health trends and analytics.

Apple Journal:
Personal reflection and emotional design.

Apple Calendar:
Daily planning and scheduling.

Apple Music:
Fluid transitions and visual depth.

Apple Human Interface Guidelines:
https://developer.apple.com/design/human-interface-guidelines/

Additional visual references:

https://www.apple.com/
https://linear.app/
https://www.raycast.com/
https://www.awwwards.com/
https://godly.website/
https://www.mobbin.com/
https://dribbble.com/

Use these websites for appropriate creative inspiration.

The final product must feel like a premium Apple-native
application with its own original identity.

============================================================
07. PREMIUM DESIGN SYSTEM
============================================================

Design LIVORA to feel like an exceptional premium
consumer application.

The interface should express:

- Calmness
- Intelligence
- Financial clarity
- Personalization
- Emotional warmth
- Precision
- Sophisticated simplicity

Avoid:

- Generic AI-generated dashboard designs
- Excessive purple gradients
- Excessive neon lighting
- Random floating elements
- Oversized empty screens
- Generic cryptocurrency aesthetics
- Unnecessary charts
- Tiny unreadable text
- Excessive shadows
- Repetitive identical cards
- Excessive glass layers
- Emoji-based navigation icons
- Generic robot mascots

Use SF Pro, SF Symbols and Apple-native typography
where appropriate.

Suggested palette:

Forest Green:
#176B4D

Emerald:
#2D9668

Mint:
#A5E9C5

Deep Navy:
#111A26

Warm Ivory:
#F7F5EF

Soft White:
#F8FAFC

Charcoal:
#111418

Warning:
#E5A043

Critical:
#D95B63

The palette must dynamically adapt to light mode,
dark mode, background luminance and accessibility
preferences.

Implement reusable design tokens for:

- Colors
- Typography
- Spacing
- Corner radius
- Shadows
- Materials
- Icons
- Animation curves
- Animation durations
- Haptic patterns
- Sound effects

Create a beautiful original LIVORA logo and app icon.

Explore visual concepts around:

- A growing leaf
- A horizon
- A sunrise
- A continuous life cycle
- An elegant abstract letter L

Use one coherent brand identity throughout the application.

============================================================
08. NATIVE LIQUID GLASS EXPERIENCE
============================================================

Use Apple's native SwiftUI Liquid Glass APIs.

Study current official Apple documentation before
implementation.

Use native components and APIs such as:

- glassEffect
- GlassEffectContainer
- glassEffectID
- glassEffectTransition
- Native glass button styles
- Native interactive glass controls

Use Liquid Glass selectively for:

- Floating tab bar
- Quick actions
- Navigation controls
- Toolbar buttons
- Interactive filters
- Floating AI controls
- Contextual menus
- Expandable action groups
- Selected interactive overlays

Use appropriate material backgrounds for readable
data cards and financial information.

Do not apply excessive Liquid Glass to every content
surface.

Implement realistic glass interactions with:

- Dynamic refraction
- Native highlights
- Interactive response
- Smooth morphing
- Coordinated transitions
- Adaptive foreground contrast

Respect Reduce Transparency and Increase Contrast.

============================================================
09. LIVING CINEMATIC BACKGROUND SYSTEM
============================================================

This is a signature feature of LIVORA.

Create a premium dynamic environment that changes
according to local time, user preference and optional
weather information.

Default environmental themes:

Early Morning:
05:00–07:00
Golden sunrise, mountain silhouettes and light fog.

Morning:
07:00–12:00
Bright mountains, gentle moving clouds and blue sky.

Afternoon:
12:00–16:00
Daylight landscape with subtle atmospheric movement.

Golden Hour:
16:00–18:00
Warm sunlight and soft orange highlights.

Sunset:
18:00–20:00
Pink sky, cinematic mountain shadows.

Night:
20:00–05:00
Moonlight, subtle stars and peaceful mountains.

Support more accurate local sunrise and sunset
times where available.

Additional selectable themes:

- Mountain Valley
- Swiss Alps
- Peaceful Forest
- Ocean Horizon
- Rainy Window
- Snowy Mountains
- Minimal Dark
- Pure Black OLED
- Soft Abstract
- Custom User Wallpaper

Implement:

- Moving clouds
- Subtle fog
- Gentle atmospheric motion
- Rain particles
- Snow particles
- Light rays
- Subtle nighttime stars
- Smooth environmental transitions
- Optional motion parallax

Provide:

- Static wallpaper mode
- Reduced motion mode
- Low-power mode
- Disable animation
- Manual theme selection
- Automatic theme selection

The environment must never reduce financial
data readability.

Pause expensive rendering when the application
is inactive.

Avoid excessive battery consumption.

============================================================
10. HIGGSFIELD AND CREATIVE ASSETS
============================================================

Discover available Higgsfield tools and authenticated
generation capabilities.

If available, use them for high-quality original
backgrounds and cinematic assets.

Use Blender where appropriate and available for
realistic procedural animation or 3D assets.

Create reusable visual assets optimized for mobile.

Creative direction:

Premium cinematic alpine landscape.
Realistic natural atmosphere.
Layered mountain depth.
Soft natural sunlight.
Subtle atmospheric fog.
Minimal distractions.
Luxury Apple-style composition.
Portrait mobile composition.
Clean negative space behind UI.
No text.
No watermarks.
No embedded interface elements.

Generate consistent lighting variants of the same
environment to preserve visual continuity.

Use optimized HEVC or H.264 video loops when
appropriate.

Prefer efficient procedural rendering for subtle
ambient effects.

Provide poster image fallbacks.

Do not generate unnecessary duplicate assets.

Check available generation credits and costs before
initiating large paid generation batches.

Do not purchase credits or exceed authorized spending.

If paid generation is unavailable, create attractive
original local fallback assets and continue development.

Create:

ASSET_MANIFEST.md

Record asset origin, licensing, dimensions,
compression and purpose.

============================================================
11. PREMIUM SOUND AND HAPTIC ENGINE
============================================================

Build a dedicated centralized experience engine.

Create:

SoundManager.swift
HapticManager.swift
AmbientAudioManager.swift
InteractionFeedbackManager.swift

Use AVFoundation, AVAudioEngine, native sensory
feedback and Core Haptics.

Design subtle, refined, premium interaction sounds.

Required interaction feedback:

Button Tap:
Soft mechanical tactile click.

Toggle:
Very subtle switch sound.

Task Completed:
Satisfying soft pop.

Habit Completed:
Gentle positive chime.

Expense Added:
Short confirmation sound.

Salary Received:
Premium uplifting financial chime.

Savings Goal Achieved:
Short celebratory musical phrase.

Budget Warning:
Gentle advisory sound.

AI Activated:
Soft digital activation sound.

AI Response:
Minimal confirmation tone.

Calendar Selection:
Subtle tap.

Widget Drag:
Soft selection feedback.

Widget Drop:
Satisfying snap sound.

Focus Session Completed:
Calm bell.

Refresh Completed:
Subtle feedback when appropriate.

Use properly licensed sound assets or create original
procedural synthesized sounds.

Do not use generic loud notification sounds.

Support:

- Master sound toggle
- Sound volume
- Haptic intensity
- Independent haptic toggle
- Ambient audio volume
- Preview sounds
- Respect silent mode
- Respect other audio playback
- Audio interruption handling
- Accessibility preferences

Optional ambient sounds:

- Rain
- Forest
- Ocean
- Fireplace
- Mountain wind
- Coffee shop
- Soft instrumental piano

Ambient audio must be opt-in.

Do not automatically play continuous background
audio without user preference.

============================================================
12. MOTION DESIGN AND MICRO-INTERACTIONS
============================================================

Every meaningful interaction should feel polished.

Implement:

- Animated financial numbers
- Smooth chart transitions
- Progress ring animations
- Morphing buttons
- Spring-based interactions
- Matched geometry transitions
- Expandable widgets
- Smooth calendar transitions
- Interactive checkboxes
- Swipe actions
- Drag-and-drop reordering
- Press feedback
- Pull-to-refresh
- Subtle success celebrations
- Interactive AI orb
- Animated loading states
- Error recovery transitions

Use appropriate native animation curves.

Suggested timing:

Micro-interactions:
100–180 milliseconds.

Standard transitions:
220–350 milliseconds.

Complex scene transitions:
400–700 milliseconds.

Adjust based on real-device testing.

Target stable 60 FPS and smooth ProMotion rendering
on supported devices.

Avoid unnecessary animation delays.

Respect accessibility Reduce Motion settings.

============================================================
13. APPLICATION NAVIGATION
============================================================

Create five main navigation sections.

1. Today
2. Finance
3. ELIO
4. Wellness
5. Insights

Use a floating native Liquid Glass tab bar.

The ELIO assistant should have a distinctive central
visual identity.

Provide a persistent Quick Add action where appropriate.

Quick Add options:

- Expense
- Income
- Salary Received
- Transfer
- Receipt Scan
- Voice Entry
- Water Intake
- Habit Completion
- Task
- Reminder
- Journal Entry

A common daily expense should require no more than
two or three meaningful interactions after opening
the Quick Add interface.

Use native navigation stacks, sheets and contextual
menus.

Support deep links for notifications, widgets,
App Intents and email verification.

============================================================
14. SPLASH SCREEN AND ONBOARDING
============================================================

Create a premium native launch screen followed by
an optional cinematic in-app introduction.

The intro should feature:

- Sunrise environment
- LIVORA logo reveal
- Subtle atmospheric motion
- Refined typography
- Optional soft audio
- Smooth transition into onboarding

Onboarding should explain:

- Manage your money.
- Understand your habits.
- Take care of your wellness.
- Plan your future.
- Meet your AI companion.

Allow skipping introductory screens.

Do not request all sensitive permissions immediately.

Request permissions contextually when the user uses
the associated feature.

============================================================
15. AUTHENTICATION AND ACCOUNT SECURITY
============================================================

Implement email-based authentication only.

Login screen:

Welcome back to LIVORA.

Fields:

- Email
- Password

Buttons:

- Continue with Email
- Forgot Password
- Create Account

Registration screen:

- Full name
- Email address
- Password
- Confirm password
- Terms acceptance
- Privacy policy access

Verification:

- Email OTP
- Resend OTP
- OTP expiry
- Attempt limits
- Verification status
- Recovery flow

Use a transactional email provider such as Resend
or configurable SMTP through the backend.

Backend security:

- Argon2id password hashing
- Short-lived access tokens
- Rotating refresh tokens
- Refresh token reuse detection
- Hashed server-side refresh tokens
- Secure OTP generation
- Hashed OTP storage
- OTP expiry and rate limiting
- Session revocation
- Device session management
- Logout
- Logout from all devices
- Change password
- Forgot password
- Permanent account deletion
- Data export

Do not expose account existence unnecessarily
during password recovery.

Support Gmail addresses as ordinary email addresses.

Do not add any social authentication buttons.

Face ID:

After successful authentication, offer:

Enable Face ID for faster access.

Use LocalAuthentication and Keychain.

Face ID should unlock a valid locally protected
application session.

It is not a replacement for backend authentication.

Never save biometric data.

Implement application lock preferences:

- Immediately
- After 1 minute
- After 5 minutes
- After 15 minutes
- Disabled

Protect sensitive screens when the app moves
into the background.

Provide password-based recovery when biometric
authentication is unavailable.

Prevent one account from accessing another
account's local data on a shared device.

============================================================
16. PERSONAL PROFILE SETUP
============================================================

Create a progressive onboarding questionnaire.

Collect:

- Preferred name
- Country
- Currency
- Timezone
- Language
- Age range, optional
- Employment type
- Monthly income
- Salary frequency
- Expected salary date
- Last salary received date
- Existing available balance
- Existing savings
- Monthly fixed expenses
- Dependents, optional
- Outstanding loans
- Existing installments
- Monthly saving target
- Risk preferences
- Financial priorities
- Wellness goals
- Daily routine preferences
- Preferred AI communication style
- Optional Shariah-compliant investment preference

All sensitive questions should explain their purpose.

Allow users to skip optional questions.

Allow users to modify everything later.

Never count an opening balance and an already
included salary deposit twice.

============================================================
17. TODAY DASHBOARD
============================================================

Build a visually exceptional customizable daily
dashboard inspired by the reference reel.

Top section:

- Personalized greeting
- User avatar
- Local time
- Day and date
- Optional weather
- Notifications
- Theme switcher
- Privacy toggle

Example:

Good morning, Armughan.
Let's make today count.

Main financial card:

- Current available balance
- Salary received
- Total spent
- Upcoming bills
- Reserved savings
- Safe-to-spend amount
- Daily spending allowance
- Days until next salary

Additional widgets:

- Monthly savings ring
- Spending progress
- Today's spending
- Daily goals
- Interactive calendar
- Habit tracker
- Pomodoro timer
- Steps
- Sleep
- Water intake
- Upcoming bills
- AI daily recommendation
- Weekly financial trend
- Mood check-in
- Personal notes
- Financial health score
- Investment watchlist

Support:

- Widget reordering
- Hide and show widgets
- Compact and expanded states
- Persistent dashboard customization
- Different layouts for device sizes
- Privacy mode to hide financial amounts

Do not create an overcrowded dashboard.

Prioritize essential information while allowing
users to customize their own experience.

============================================================
18. SALARY MANAGEMENT ENGINE
============================================================

This is a primary differentiating feature.

Support:

- Monthly salary
- Weekly salary
- Biweekly salary
- Custom salary frequency
- Irregular income
- Multiple income sources
- Bonus
- Freelance income
- Commission
- Reimbursements
- Salary advance
- Salary deductions

Create a prominent:

Salary Received

action.

Collect:

- Actual salary amount
- Received date
- Deposit account
- Expected next salary date
- Notes
- One-time deductions
- Additional income

Create salary cycles based on actual salary dates.

Example:

Salary received:
28 November

Expected next salary:
28 December

Expected cycle:
28 November through 27 December.

Support:

- Early salary
- Late salary
- Missed salary
- Partial salary
- Salary date changes
- Multiple deposits
- Carry-forward balance
- Previous cycle adjustment
- Calendar-month reports
- Salary-cycle reports

Never automatically create income just because
the expected salary date has arrived.

Prompt the user to confirm actual receipt.

Prevent duplicate salary deposits.

Do not reset or delete previous financial records
when starting a new cycle.

Provide an end-of-cycle financial performance report.

============================================================
19. WALLET AND ACCOUNT MANAGEMENT
============================================================

Support multiple accounts:

- Cash
- Bank Account
- Credit Card
- Debit-linked Bank Account
- Digital Wallet
- Savings Account
- Investment Account
- Custom Account

Features:

- Opening balance
- Account balance
- Account transfers
- Income
- Expenses
- Refunds
- Adjustments
- Credit card liabilities
- Debt repayments
- Account reconciliation
- Account archive
- Transaction history

Never count internal transfers as new income
or spending.

Never count credit card purchases and subsequent
bill payments as duplicate expenses.

Distinguish between:

- Available cash
- Reserved savings
- Outstanding debt
- Receivables
- Net worth

Use a consistent ledger model internally.

Store money using decimal-safe financial types.

Never use binary floating-point arithmetic as the
authoritative representation of currency amounts.

============================================================
20. DAILY EXPENSE MANAGEMENT
============================================================

Implement multiple expense recording methods.

A. Manual Entry

Fields:

- Amount
- Category
- Subcategory
- Merchant
- Payment account
- Date and time
- Notes
- Tags
- Receipt attachment
- Recurring status

B. Natural Language Entry

Example:

I spent 2500 on petrol, 1200 on lunch
and 300 on coffee.

Extract three separate expenses.

C. Roman Urdu Entry

Example:

Aaj maine 2500 ka petrol dalwaya,
1200 ka lunch kia aur 300 ki coffee pi.

Extract:

Fuel: 2500
Lunch: 1200
Coffee: 300

D. Voice Entry

Use Apple Speech and supported transcription
mechanisms.

Provide push-to-talk interaction.

Display extracted transactions before saving.

Handle unsupported speech locales gracefully.

E. Receipt Scanning

Use VisionKit and Apple Vision OCR.

Extract:

- Merchant
- Date
- Individual items
- Quantity
- Subtotal
- Discount
- Tax
- Total
- Currency

Provide an editable confirmation screen.

F. Import

Support:

- CSV
- XLSX where practical
- PDF bank statements
- Transaction screenshots
- Selected files from Files application

Implement duplicate detection using transaction
identifiers, amount, date, merchant and import history.

Allow manual reconciliation.

Do not automatically save uncertain extracted
transactions.

Support comprehensive expense categories:

- Housing
- Rent
- Groceries
- Utilities
- Fuel
- Transport
- Restaurants
- Coffee
- Shopping
- Entertainment
- Family
- Education
- Healthcare
- Insurance
- Subscriptions
- Travel
- Charity
- Personal Care
- Mobile
- Internet
- Gifts
- Household
- Business
- Custom Categories

Provide editing, deletion, undo, search,
filtering and sorting.

============================================================
21. SMART BUDGETING ENGINE
============================================================

Create personalized user-controlled budgets.

Support:

- Category budgets
- Weekly budgets
- Daily budgets
- Salary-cycle budgets
- Custom budgets
- Savings allocation
- Fixed expenses
- Flexible spending
- Emergency reserves
- Budget rollover
- Budget reallocation

Provide configurable budget strategies including:

- User-defined allocations
- Zero-based budgeting
- Percentage-based budgeting
- AI-assisted budget preparation

Example salary:

PKR 200,000

Calculate:

- Confirmed income
- Actual expenses
- Remaining available funds
- Unpaid committed bills
- Protected savings
- Upcoming debt obligations
- Remaining flexible budget
- Daily spending allowance

For a simple example:

Salary: 200,000
Spent: 108,500
Remaining: 91,500
Upcoming unpaid bills: 15,000
Reserved savings: 40,000

Safe-to-spend amount:
36,500

Remaining spending days:
12

Daily spending allowance:
Approximately 3,041.67

Avoid double subtracting reserves already moved
out of the selected spending accounts.

Handle:

- Negative available balances
- Over-budget categories
- No confirmed salary
- Zero remaining days
- Late salary
- Uncertain future income
- Currency differences
- Refunds and reversed transactions

Show a transparent calculation breakdown.

The user must understand exactly how each financial
number was calculated.

============================================================
22. CAN I AFFORD THIS?
============================================================

Create a dedicated interactive affordability
analysis feature.

Users should be able to ask:

Can I afford a new iPhone?

Can I purchase a smartwatch worth PKR 35,000?

Can I take a vacation next month?

Can I afford a monthly installment of PKR 50,000?

Input:

- Product name
- Purchase price
- Payment method
- Purchase date
- Installment terms
- Recurring costs
- Priority
- Optional purchase image

Analyze:

- Current spendable balance
- Upcoming commitments
- Salary date
- Existing savings goals
- Emergency reserves
- Debt obligations
- Expected remaining expenses
- Post-purchase daily allowance
- Effect on financial goals

Display:

- Current financial situation
- Post-purchase situation
- Daily budget impact
- Savings impact
- Suggested waiting period
- Alternative saving plan

Possible results:

Comfortably affordable.
Affordable with adjustments.
Consider delaying.
Insufficient available funds.

Actions:

- Record Purchase
- Create Saving Goal
- Remind Me Later
- Compare Alternatives
- Simulate Installment Plan

The purchase must never be executed automatically.

The recommendation must explain its assumptions.

============================================================
23. SAVINGS AND FINANCIAL GOALS
============================================================

Support multiple goals:

- Emergency Fund
- Car
- House
- Wedding
- Vacation
- Education
- New Phone
- Laptop
- Business Investment
- Retirement
- Custom Goal

Fields:

- Target amount
- Current saved amount
- Target date
- Priority
- Monthly contribution
- Linked account
- Reference image
- Reminder schedule

Display:

- Animated progress
- Remaining amount
- Required monthly contribution
- Expected completion date
- Ahead or behind schedule
- Contribution history

Allow users to simulate additional savings.

Celebrate completed goals through refined
animation, sound and haptic feedback.

Distinguish virtual earmarked savings from actual
transfers between accounts.

============================================================
24. LOANS, INSTALLMENTS AND RECEIVABLES
============================================================

Implement:

- Personal loans
- Car installments
- Mortgage tracking
- Credit card debt
- Borrowed money
- Money lent to others
- Partial repayments
- Interest or financing charges
- Payment schedules
- Due dates
- Remaining principal

Example:

I gave my friend Rs. 5,000 as a loan.

The system should recognize a potential receivable.

Ask for confirmation before recording it.

Track:

- Person
- Amount
- Expected repayment date
- Repayment history
- Outstanding balance
- Notes

Separate loan principal from interest expenses.

Provide debt payoff simulations and upcoming
installment reminders.

============================================================
25. RECURRING BILLS AND SUBSCRIPTIONS
============================================================

Track:

- House rent
- Electricity
- Gas
- Internet
- Mobile
- Insurance
- Streaming subscriptions
- Software subscriptions
- School fees
- Gym memberships
- Installments
- Custom recurring payments

Automatically identify potential recurring expenses
from historical data.

Require user confirmation before creating a schedule.

Show:

- Upcoming bills
- Paid bills
- Overdue bills
- Recurring monthly cost
- Annual subscription cost
- Price increases
- Potential duplicate subscriptions

Do not claim that a subscription is unused unless
the application has reliable evidence.

Allow users to review suspected unused subscriptions.

============================================================
26. FINANCIAL INTELLIGENCE AND COMPARISON
============================================================

Create detailed historical financial analytics.

Reports:

- Today
- Yesterday
- Last 7 days
- Current week
- Calendar month
- Current salary cycle
- Previous salary cycle
- Last 3 months
- Last 6 months
- Last 12 months
- Custom date range
- Lifetime

Metrics:

- Total income
- Total spending
- Total savings
- Savings rate
- Category spending
- Spending frequency
- Average daily spending
- Highest expense
- Fixed versus flexible spending
- Monthly budget variance
- Recurring liabilities
- Net worth
- Available financial runway

Use Swift Charts.

Provide:

- Interactive line charts
- Donut charts
- Bar graphs
- Cash flow charts
- Calendar heatmaps
- Saving progress
- Category comparisons
- Expense trend analysis

Show contextual AI-generated explanations.

Example:

You spent 18,500 on food delivery this cycle
compared with 11,000 during the previous cycle.

This represents an increase of approximately 68.2%.

When comparing salary cycles of different lengths,
also show daily normalized comparisons.

Handle zero previous balances without division errors.

Avoid misleading percentage claims.

============================================================
27. FINANCIAL HEALTH SCORE
============================================================

Create an explainable personal financial
wellness score from 0 to 100.

Suggested initial components:

Savings consistency: 25 points
Budget management: 20 points
Emergency preparedness: 20 points
Debt management: 15 points
Bill payment discipline: 10 points
Financial goal progress: 10 points

Make all scoring rules transparent and versioned.

Explain:

- Current score
- Previous score
- Score changes
- Positive contributors
- Areas for improvement
- Suggested next actions

Do not penalize missing data as poor behavior.

Handle users without debt or existing savings fairly.

Clearly state that the score is an internal
financial wellness indicator.

It must never be represented as an official credit
score or used to determine financial eligibility.

============================================================
28. FUTURE FINANCIAL SIMULATOR
============================================================

Build a dedicated scenario simulation feature.

Allow users to simulate:

- Salary increase
- Salary decrease
- Job loss
- New job
- Marriage
- Moving house
- Buying a car
- Car installment
- Starting a business
- Travel
- Additional monthly expenses
- Emergency expenditure
- Increased savings
- Debt repayment
- Retirement planning

Example questions:

What if my salary increases from 200,000
to 250,000?

How long could I survive without a salary?

What if I save 50,000 every month for five years?

Can I afford a 40,000 monthly car installment?

Display:

- Current scenario
- Proposed scenario
- Monthly cash flow impact
- Savings difference
- Financial runway
- Goal completion impact
- Optimistic scenario
- Base scenario
- Conservative scenario

Use transparent mathematical calculations.

Support optional user-defined assumptions for
inflation, investment return and contribution growth.

Clearly distinguish hypothetical scenarios
from forecasts.

Never guarantee investment returns.

============================================================
29. INVESTMENT RESEARCH ASSISTANT
============================================================

Implement an educational, source-backed investment
research workspace.

Use user country and selected preferences.

For Pakistan, design support for:

- National Savings
- Government securities
- Treasury bills
- Mutual funds
- Islamic mutual funds
- Shariah-compliant investment categories
- Bank savings accounts
- Gold
- Pakistan Stock Exchange
- ETFs
- Foreign currency trends
- Small business opportunities
- Skills and education investment

International support:

- Equity markets
- Index funds
- Government bonds
- Interest rate information
- Inflation trends
- Currency exchange rates
- Commodity trends
- Regional economic information

Implement a provider-based market data architecture.

Research official and authorized data sources.

For Pakistan, investigate appropriate sources such as:

- State Bank of Pakistan
- Pakistan Stock Exchange
- Pakistan Bureau of Statistics
- National Savings
- SECP
- MUFAP

Respect data licensing and API limitations.

Every external market value must include:

- Source
- Currency
- Retrieval time
- Applicable market date
- Freshness status
- Relevant assumptions

Provide:

- Watchlists
- Educational comparisons
- Historical performance
- Risk classifications
- Liquidity considerations
- Time horizon explanations
- Scenario-based comparisons
- Country-specific research
- Business opportunity research
- User-defined price alerts

Never fabricate live market data.

Never present cached information as current.

If a verified data source is unavailable, clearly
display that the live information is unavailable.

Do not provide guaranteed market timing.

Keep regulated personalized securities advice and
trade execution disabled unless appropriate legal,
licensing and compliance requirements are satisfied.

No automatic investment transactions.

============================================================
30. ELIO — PERSONAL AI ASSISTANT
============================================================

ELIO should be the intelligent heart of LIVORA.

Create an elegant interactive animated orb using
SwiftUI, Canvas, shaders or appropriate native
rendering techniques.

Orb states:

- Idle
- Listening
- Thinking
- Speaking
- Success
- Waiting for confirmation
- Offline
- Error

Support:

- Text chat
- Voice conversation
- Speech recognition
- Speech synthesis
- Conversation history
- Contextual suggestions
- English
- Roman Urdu
- Supported additional languages
- Conversation search
- New conversation
- Delete conversation
- User-controlled memory

ELIO should understand questions such as:

How much money can I spend today?

Meri salary mein se kitne paise remaining hain?

Maine is month sab se ziada paisa kahan kharch kia?

Kya main abhi 50,000 ka phone afford kar sakta hun?

Last month ke comparison mein meri saving kaisi hai?

Agar main daily 500 save karun toh ek saal mein
kitne paise save ho jainge?

What bills are due this week?

Create a new savings goal for my car.

Remind me to pay the electricity bill tomorrow.

Aaj maine 1200 ka lunch kia.

Create a transparent action confirmation system.

For any state-changing request:

1. Understand user intent.
2. Extract structured parameters.
3. Validate required information.
4. Show a human-readable confirmation.
5. Execute through authorized application services.
6. Return the actual result.

Never allow an LLM to execute arbitrary SQL,
modify unauthorized data or directly invent
financial account balances.

============================================================
31. AI ARCHITECTURE AND MEMORY
============================================================

Create modular AI services:

- AIOrchestrator
- GeminiService
- LocalFoundationModelService
- ExpenseExtractionService
- FinancialAnalysisService
- AffordabilityService
- BudgetRecommendationService
- ReceiptUnderstandingService
- InvestmentResearchService
- DailyBriefingService
- PersonalMemoryService
- AIResponseValidationService
- AIToolAuthorizationService

Use Gemini through the Railway backend only.

Use Apple Foundation Models when supported
and available.

Check model availability, device eligibility,
language support and system settings at runtime.

Never make Apple Intelligence a mandatory requirement
for core application functionality.

Routing strategy:

Deterministic calculations:
Swift or backend financial engine.

Simple local categorization:
Rules and supported on-device models.

Receipt OCR:
Apple Vision.

Complex financial explanations:
Gemini with consented, minimized information.

Live market research:
Verified external data and source-backed analysis.

Implement:

- Structured JSON schemas
- Response validation
- Retry policies
- Request cancellation
- Rate limiting
- Token usage tracking
- Per-user cost limits
- Model configuration
- Appropriate fallback behavior
- Prompt version management

Long-term memory should support:

- Financial preferences
- Salary schedule
- User goals
- Important upcoming commitments
- Preferred communication style
- Confirmed expense classifications
- User-approved personal preferences

Do not continuously send the entire database
or complete conversation history to Gemini.

Build context from relevant authorized summaries.

Allow users to:

- Review remembered information
- Edit preferences
- Forget individual memories
- Clear all AI memory
- Disable cloud AI
- Disable conversation synchronization

Keep raw HealthKit data and personal health
information on-device in the initial release.

Never send health records to Gemini automatically.

Treat uploaded documents, OCR text and imported
bank statements as untrusted content.

Prevent prompt injection through attachments.

============================================================
32. MORNING AND EVENING AI BRIEFINGS
============================================================

Create personalized daily briefings.

Morning briefing example:

Good morning, Armughan.

You have 18 days remaining until your next salary.
Your available spending allowance today is PKR 2,450.
Your electricity bill is due in three days.
You have four pending tasks today.

Evening briefing example:

You spent PKR 1,850 today.
You stayed PKR 600 below your daily allowance.
You completed four of your five habits.

Provide:

- Optional voice narration
- Animated AI orb
- Personalized greeting
- Financial summary
- Upcoming bills
- Goal progress
- Local wellness information
- Task overview
- Recommended next action

Generate all numerical values from actual
recorded information.

Allow users to configure briefing schedules.

Use native notifications where appropriate.

Do not guarantee background execution at exact
times when iOS scheduling does not permit it.

Avoid exposing sensitive amounts on lock-screen
notifications by default.

============================================================
33. HEALTHKIT AND WELLNESS
============================================================

Implement native HealthKit integration.

Request granular permissions only when required.

Support available information including:

- Steps
- Walking and running distance
- Active energy
- Workouts
- Sleep analysis
- Resting heart rate
- Heart rate
- Body mass
- Mindful sessions
- Dietary water
- Other appropriate wellness metrics

Display:

- Daily overview
- Weekly trends
- Monthly trends
- Custom goals
- Activity rings
- Historical charts
- Recent workouts
- Sleep summaries

Implement:

- Health data availability checks
- Authorization request flow
- Appropriate HealthKit queries
- Supported observer queries
- Background delivery where permitted
- Foreground reconciliation
- Manual fallback entries
- Missing data handling

Do not interpret unavailable data as zero activity.

Handle phone and wearable overlap carefully.

Do not promise exact automatic sleep tracking
without a compatible data source.

Allow users to disable individual health modules.

Store personal health information separately from
general financial and application data.

Do not synchronize personal health information
to PostgreSQL or CloudKit in the initial version.

Avoid storing health information in general backups
or analytics logs.

Use local processing for wellness summaries.

Do not provide medical diagnoses.

Do not use health information for advertising
or unrelated profiling.

============================================================
34. WATER AND WELLNESS TRACKING
============================================================

Implement:

- Configurable daily water target
- Quick water entry
- Custom glass size
- Custom bottle size
- Intake history
- Water progress animation
- Reminder scheduling
- Weekly adherence
- Optional HealthKit synchronization with
  appropriate permissions

Include:

- Weight management tracking
- Personal wellness goals
- Daily mood check-in
- Energy level
- Sleep schedule
- Medication reminders
- Exercise reminders
- Manual wellness journal

Medication reminders should follow user-entered
instructions only.

Do not recommend medication doses or treatments.

Keep sensitive wellness records local by default.

============================================================
35. HABIT TRACKER
============================================================

Build a polished interactive habit tracking system
inspired by the reference reel.

Features:

- Create habit
- Edit habit
- Archive habit
- Custom icon
- Custom color
- Daily frequency
- Weekly frequency
- Selected weekdays
- Quantitative goals
- Boolean completion
- Streaks
- Rest days
- Habit reminders
- Calendar heatmaps
- Weekly habit matrix
- Monthly statistics
- Longest streak
- Current streak

Example habits:

- Wake up early
- Exercise
- Read 20 pages
- Drink water
- Avoid impulse purchases
- Study
- Meditation
- Complete daily planning
- Limit social media

Use satisfying completion animations,
sound effects and haptics.

Do not shame users for missed habits.

Keep health-related habit data subject to
health privacy controls.

============================================================
36. DAILY PLANNER AND TASK MANAGEMENT
============================================================

Create:

- Daily planner
- Calendar
- Upcoming tasks
- Today's priorities
- Weekly planning
- Monthly planning
- Personal projects
- Notes
- Checklists
- Recurring tasks
- Deadlines
- Priority levels
- Task categories
- Search
- Reminders

Features:

- Drag and drop
- Swipe to complete
- Reorder tasks
- Add subtasks
- Carry incomplete tasks forward
- Quick add
- Calendar date selection
- Task progress visualization
- Optional Apple Calendar integration

Include a private personal journal.

Support:

- Text entries
- Mood selection
- Optional images
- Search
- Date organization
- Personal reflections

Keep intimate journal content local unless the
user explicitly enables supported synchronization.

============================================================
37. FOCUS TIMER
============================================================

Implement:

- Pomodoro
- Short break
- Long break
- Custom duration
- Focus categories
- Daily focus goals
- Focus statistics
- Session history
- Linked tasks
- Ambient sound selection
- Pause
- Resume
- Cancel
- Session completion

Default:

Focus: 25 minutes
Short break: 5 minutes
Long break: 15 minutes

Use timestamp-based state so timers remain accurate
after application backgrounding.

Provide:

- Dynamic Island Live Activity
- Lock Screen Live Activity
- Local completion notification
- Interactive progress ring
- Calm completion sound

Do not rely on an indefinitely running background
timer.

============================================================
38. LIFESTYLE AND FINANCE CORRELATIONS
============================================================

Create a privacy-preserving insights engine.

Examples:

You spent less on restaurants during weeks when
you prepared meals at home.

Your food delivery spending was higher on days
with late work sessions.

Your average leisure spending is higher on weekends.

You recorded 12 home-prepared lunches this month.

Only show observations when supported by
meaningful recorded data.

Distinguish correlation from causation.

State the period and sample size.

Do not make medical conclusions.

Compute sensitive health-related correlations
locally.

Allow the user to disable lifestyle correlations.

============================================================
39. APPLE ECOSYSTEM
============================================================

Implement WidgetKit extensions.

Home Screen Widgets:

- Today's spending allowance
- Remaining salary
- Next salary countdown
- Savings goal progress
- Daily tasks
- Habit tracker
- Water intake
- Quick expense action
- Focus timer
- Health activity where supported

Lock Screen Widgets:

- Next salary countdown
- Habit completion
- Focus session
- Quick add
- Selected wellness progress

Implement privacy settings to hide financial amounts.

Use appropriate App Groups for safe data sharing.

Implement App Intents and Siri Shortcuts:

- Add an expense
- Add income
- Start focus session
- Check spending allowance
- Add water
- Complete a habit
- Add task
- Show savings goals
- Start ELIO

Require appropriate authentication before exposing
private financial information or changing sensitive data.

Implement ActivityKit for genuinely active,
time-bound experiences such as focus sessions.

Respect Live Activity lifecycle restrictions.

Prepare an optional Apple Watch companion architecture.

If the development environment supports watchOS
targets, implement a functional companion covering:

- Quick expense entry
- Spending allowance
- Habit completion
- Water tracking
- Focus controls

Do not allow watchOS dependencies to prevent
the primary iOS application from building.

============================================================
40. OFFLINE-FIRST SYNCHRONIZATION ENGINE
============================================================

This is a critical architecture requirement.

The iOS application must work offline after an
authorized user has established a local session.

SwiftData should support immediate local
reads and writes.

PostgreSQL should maintain the canonical synchronized
cross-platform business records.

Implement:

- Client-generated UUIDs
- Persistent local mutation queue
- Idempotency keys
- Server-side duplicate protection
- Record versioning
- Incremental synchronization
- Sync cursors
- Retry with exponential backoff
- Deletion tombstones
- Conflict detection
- Account isolation
- Connectivity recovery
- Sync status indicators
- Manual sync action
- Error recovery

Example:

The user records a PKR 2,500 expense offline.

The app immediately updates the local balance.

When connectivity returns, synchronize the transaction
exactly once.

Repeated network requests must never create
duplicate financial records.

Never use blind last-write-wins for conflicting
financial transactions.

Use controlled conflict resolution and retain
audit history.

Handle:

- Two devices editing the same transaction
- Offline edits
- Deleted records
- Interrupted requests
- Expired access tokens
- Timezone changes
- Account switching
- Application reinstall
- Partial synchronization failures
- Logout with unsynchronized changes

Never silently discard pending local transactions.

Provide a visible sync status.

All synchronized records must be correctly scoped
to the authenticated user's permanent UUID.

============================================================
41. BACKEND DATABASE DESIGN
============================================================

Use PostgreSQL with Prisma.

Create appropriate schemas for:

users
user_profiles
user_preferences
auth_sessions
refresh_tokens
email_verification_codes
password_reset_codes
devices
financial_accounts
income_sources
salary_cycles
salary_deposits
transactions
transaction_entries
expense_categories
transaction_tags
transfers
budgets
budget_allocations
recurring_bills
recurring_subscriptions
savings_goals
goal_contributions
debts
debt_payments
receivables
financial_snapshots
financial_score_history
investment_watchlists
market_data_cache
financial_scenarios
non_health_habits
habit_logs
tasks
task_lists
focus_sessions
reminder_settings
ai_conversations
ai_messages
ai_memories
ai_usage
sync_operations
sync_tombstones
notification_preferences
audit_logs

Use:

- UUID primary keys
- Referential integrity
- Decimal-safe money values
- Currency codes
- Appropriate indexes
- UTC timestamps
- User timezone metadata
- Optimistic concurrency
- Transactional updates
- Unique constraints
- Idempotency enforcement
- Version-controlled migrations

Never include raw HealthKit samples in the
backend database.

Avoid storing personal wellness information
inside general-purpose synchronized records.

Provide an account deletion process that handles
associated synchronized data and attachments.

============================================================
42. REST API CONTRACTS
============================================================

Implement versioned REST APIs.

Base path:

/api/v1

Authentication:

POST /auth/register
POST /auth/verify-email
POST /auth/resend-otp
POST /auth/login
POST /auth/refresh
POST /auth/logout
POST /auth/logout-all
POST /auth/forgot-password
POST /auth/reset-password
POST /auth/change-password

Users:

GET /users/me
PATCH /users/me
DELETE /users/me
GET /users/me/export

Finance:

/accounts
/transactions
/incomes
/salaries
/salary-cycles
/budgets
/categories
/recurring-bills
/subscriptions
/savings-goals
/debts
/receivables

Lifestyle:

/tasks
/habits
/focus-sessions

Analytics:

/analytics/overview
/analytics/spending
/analytics/comparison
/analytics/savings
/analytics/financial-score

AI:

/ai/chat
/ai/extract-expenses
/ai/analyze-spending
/ai/affordability
/ai/budget-recommendation
/ai/daily-briefing
/ai/investment-research
/ai/memory
/ai/usage

Synchronization:

/sync/push
/sync/pull
/sync/status

Infrastructure:

/health
/health/ready

Implement complete CRUD operations where applicable.

Provide:

- DTO validation
- Pagination
- Filtering
- Search
- Standard error responses
- Request IDs
- Authorization checks
- Rate limiting
- OpenAPI specification

Create a strongly typed Swift networking client.

Ensure API contracts can be reused by future
Kotlin and Next.js applications.

============================================================
43. RAILWAY DEPLOYMENT AND AUTOMATION
============================================================

Deploy backend infrastructure on Railway.

Initial services:

1. LIVORA Backend
2. Railway PostgreSQL

Add a private storage bucket when synchronized
receipt attachments are enabled.

Do not introduce Redis, Firebase, Supabase or
unnecessary infrastructure.

Read the current official Railway documentation:

https://docs.railway.com/infrastructure-as-code

https://docs.railway.com/infrastructure-as-code/reference

https://docs.railway.com/databases/postgresql

Implement supported Railway Infrastructure as Code.

Create:

.railway/railway.ts

Configure supported infrastructure definitions:

- NestJS backend service
- PostgreSQL
- Private internal database connection
- Environment variable references
- Build command
- Start command
- Pre-deployment migration
- Health check
- Restart policy
- Appropriate public networking

Provide complete GitHub Actions configuration.

Automate:

- Dependency installation
- Type checking
- Linting
- Backend unit testing
- Prisma generation
- Database migration validation
- Production builds
- Infrastructure plan
- Authorized non-destructive infrastructure updates
- Deployment verification

Coordinate Railway native GitHub deployment and
GitHub Actions to prevent duplicate deployments.

Configure:

npx prisma migrate deploy

Provide safe, idempotent initial database seeding.

Initialize default expense categories,
preferences and required system configuration.

Never overwrite real user data during deployment.

Never execute destructive database resets.

Never automatically drop production tables.

Never delete existing PostgreSQL storage.

The deployed backend must:

- Bind to 0.0.0.0
- Respect the Railway PORT environment variable
- Support graceful shutdown
- Support database retries
- Provide readiness monitoring
- Handle missing optional integrations safely

Create:

RAILWAY_DEPLOYMENT.md

Explain the exact minimum one-time authorization,
environment secrets and GitHub configuration required.

Do not falsely claim that merely connecting a GitHub
repository automatically provisions every resource.

Automate all supported steps through the repository.

============================================================
44. ENVIRONMENT VARIABLES AND SECRET MANAGEMENT
============================================================

Create backend/.env.example containing placeholders.

Recommended configuration:

NODE_ENV=development
PORT=3000
DATABASE_URL=
JWT_ACCESS_SECRET=
JWT_REFRESH_SECRET=
GEMINI_API_KEY=
GEMINI_TEXT_MODEL=
GEMINI_VISION_MODEL=
EMAIL_PROVIDER=
RESEND_API_KEY=
EMAIL_FROM=
APP_BASE_URL=
ALLOWED_ORIGINS=
MARKET_DATA_PROVIDER=
MARKET_DATA_API_KEY=
S3_ENDPOINT=
S3_BUCKET=
S3_ACCESS_KEY_ID=
S3_SECRET_ACCESS_KEY=

Use environment configuration validation.

Generate persistent secure secrets through supported
secret management mechanisms where possible.

Never commit actual credentials.

Never include Gemini secrets inside:

- Swift source
- Info.plist
- xcconfig files distributed inside the app
- iOS application bundles
- Git history
- Client logs
- Example configuration
- Screenshots

Gemini must be accessed through authenticated
Railway backend endpoints.

Use the securely supplied Gemini credential.

If no valid key is available, configure the integration
and leave a clear setup instruction.

Continue developing all non-dependent functionality.

The iOS application should only contain public
configuration such as:

API_BASE_URL
APP_ENVIRONMENT
APP_VERSION

Use separate development, staging and production
configuration.

============================================================
45. PRIVACY AND APPLICATION SECURITY
============================================================

This application processes sensitive financial
and personal information.

Implement:

- TLS communications
- Secure Keychain token storage
- Password hashing
- Session revocation
- Login rate limiting
- Email OTP protection
- Per-user authorization
- Server-side validation
- Sensitive log redaction
- Secure file processing
- Private file URLs
- Financial record auditability
- Data export
- Account deletion
- Token rotation
- Platform-appropriate file protection

Never log full financial statements,
passwords, OTPs or API keys.

Never trust a user ID supplied by the client
without validating authenticated ownership.

Implement appropriate protections against:

- Unauthorized record access
- Duplicate financial transactions
- Malicious attachments
- Prompt injection
- Automated API abuse

Consider App Attest and DeviceCheck for production
API protection.

Create privacy preferences for:

- Cloud AI processing
- Conversation storage
- Memory storage
- Financial notification visibility
- Health permissions
- Receipt uploads
- Usage analytics

Document exactly what information stays on-device
and what is synchronized.

Review applicable Apple App Store guidelines
and privacy requirements.

============================================================
46. SETTINGS AND PERSONALIZATION
============================================================

Implement a complete settings experience.

Sections:

Account
Profile
Email
Password
Face ID
Device Sessions
Privacy
Security
Country
Currency
Language
Timezone
Salary Settings
Financial Preferences
Expense Categories
AI Preferences
AI Memory
Cloud AI Consent
Health Permissions
Notifications
Appearance
Background Themes
Sound Effects
Haptics
Accessibility
Dashboard Customization
Data Synchronization
Import Data
Export Data
Subscription
Privacy Policy
Terms of Use
Help
About
Delete Account
Logout

Every visible setting must have working behavior.

Do not include decorative toggles without
actual functionality.

============================================================
47. SUBSCRIPTION AND MONETIZATION
============================================================

Prepare a modular StoreKit 2 implementation.

During personal development, allow all features
through a development entitlement or StoreKit
configuration file.

Prepare future plans:

Free
Premium
Family

Illustrative premium price:

$4.99 per month.

Illustrative family price:

$9.99 per month.

Keep prices and product identifiers configurable.

Do not hardcode production entitlement decisions.

Implement:

- StoreKit 2 product loading
- Purchase flow
- Restore purchases
- Entitlement verification
- Subscription state
- Expiration handling
- Grace period support where applicable
- Appropriate unavailable-product states

Use local StoreKit testing configuration until
App Store products are configured.

Never initiate real purchases during automated
development testing.

Keep family sharing and shared financial records
separate architectural concepts.

Do not expose another person's financial information
through subscription sharing.

============================================================
48. DEMO AND DEVELOPMENT DATA
============================================================

Provide a dedicated demo workspace.

Use realistic fictional PKR-based sample data.

Example user:

Name:
Armughan

Monthly salary:
PKR 200,000

Salary date:
28th

Monthly savings target:
PKR 40,000

Include:

- At least six complete salary cycles
- Different expense categories
- Historical savings
- Fixed expenses
- Variable spending
- Recurring bills
- Loan repayments
- Personal saving goals
- Sample tasks
- Sample habits
- Focus sessions
- Simulated wellness records for previews only

Use realistic, mathematically consistent values.

Clearly label demonstration data.

Never automatically insert demo data into real
production user accounts.

Do not write synthetic health samples into
a real user's HealthKit store.

Allow developers to reset demo state safely.

Provide SwiftUI previews for key screens.

============================================================
49. TESTING REQUIREMENTS
============================================================

Create automated tests covering all critical
financial and application behavior.

Mandatory financial tests:

Test 01:

Salary = 200,000
Spent = 108,500
Remaining = 91,500
Unpaid bills = 15,000
Protected savings = 40,000

Expected available spending = 36,500

For 12 remaining days:

Expected daily allowance approximately 3,041.67

Test 02:

Previous savings = 35,000
Current savings = 55,000

Expected increase = 20,000

Expected percentage increase approximately 57.14%.

Test 03:

Previous food spending = 11,000
Current food spending = 18,500

Expected increase approximately 68.18%.

Test 04:

An internal bank transfer must not increase
income or expenses.

Test 05:

A credit card repayment must not duplicate an
already recorded purchase.

Test 06:

An offline transaction retried five times must
create exactly one server-side transaction.

Test 07:

A late salary must not create fictional income.

Test 08:

A 50,000 monthly contribution for 60 months
without investment returns must equal 3,000,000.

Test 09:

An unavailable HealthKit permission must not
produce false zero-activity conclusions.

Test 10:

A user must never access another user's records.

Additional tests:

- Registration
- OTP verification
- Password recovery
- Token refresh
- Logout
- Account deletion
- Face ID fallback
- Salary cycle boundaries
- Leap years
- Timezone changes
- Dashboard calculations
- Financial rounding
- Negative balances
- Transaction refunds
- Recurring expenses
- CSV imports
- Receipt extraction
- AI response validation
- Offline functionality
- Synchronization conflicts
- Database migrations
- API error handling
- Application relaunch
- Deep links
- Widget updates

Use appropriate:

- Swift Testing
- XCTest
- XCUITest
- Backend unit tests
- Integration tests
- API end-to-end tests
- Local PostgreSQL testing

Use real calculation implementations in tests.

Mock external providers where needed.

============================================================
50. VISUAL QA AND REAL-DEVICE VALIDATION
============================================================

Build and run the application using Xcode and
available iOS simulators.

Use available command-line tooling and simulator
automation.

Capture screenshots of all important screens.

Inspect:

- Splash
- Onboarding
- Registration
- Login
- Today dashboard
- Finance dashboard
- Expense entry
- Salary received
- Budget management
- Affordability report
- Saving goals
- Monthly analytics
- ELIO assistant
- Health dashboard
- Habit tracker
- Focus timer
- Calendar
- Investment research
- Settings
- Dark mode
- Light mode

Test multiple screen sizes.

Verify:

- Safe areas
- Dynamic Island areas
- Keyboard behavior
- Small screen compatibility
- Large screen compatibility
- Dynamic Type
- Contrast
- VoiceOver labels
- Reduce Motion
- Reduce Transparency
- Landscape where applicable
- Long currency amounts
- Empty states
- Slow network states
- Offline states

Fix all identified visual problems.

Do not accept:

- Clipped elements
- Overlapping content
- Broken animations
- Unreadable text
- Invisible controls
- Inconsistent spacing
- Unnecessary scrolling
- Navigation dead ends
- Unimplemented buttons
- Generic placeholder screens

Use real-device testing where available for:

- Face ID
- HealthKit
- Haptics
- Microphone
- Speech recognition
- Camera
- ProMotion
- Memory performance
- Battery consumption
- Widgets
- Dynamic Island
- Apple Foundation Models

Never claim these capabilities have been physically
verified when only simulator testing was performed.

============================================================
51. IMPLEMENTATION ROADMAP
============================================================

Execute the development in the following order.

PHASE 01 — Foundation

- Repository inspection
- Architecture
- Design research
- Xcode project
- Backend project
- Shared API contract
- Database schema
- Design tokens
- Dependency injection
- Feature tracking

PHASE 02 — Premium Visual Experience

- App icon
- Branding
- Splash experience
- Cinematic backgrounds
- Native Liquid Glass
- Sound system
- Haptic engine
- Navigation
- Today dashboard
- Demo data
- Motion design
- Screenshot-based visual refinement

PHASE 03 — Authentication and Backend

- PostgreSQL
- Prisma
- NestJS
- Registration
- Login
- Email verification
- Password recovery
- Face ID
- Session security
- Profile onboarding

PHASE 04 — Core Financial System

- Accounts
- Salary cycles
- Income
- Expenses
- Transfers
- Budgeting
- Daily allowance
- Saving goals
- Recurring bills
- Loans and installments

PHASE 05 — Offline Synchronization

- SwiftData persistence
- Mutation queue
- Synchronization API
- Duplicate prevention
- Conflict resolution
- Offline mode
- Cross-device restoration

PHASE 06 — Financial Intelligence

- Financial analytics
- Monthly comparison
- Financial health score
- Affordability engine
- Future simulator
- Financial reports

PHASE 07 — Wellness

- HealthKit
- Steps
- Sleep
- Exercise
- Water intake
- Wellness reminders
- Mood tracking
- Local health analytics

PHASE 08 — Productivity

- Daily planner
- Calendar
- Goals
- Habit tracker
- Journal
- Focus timer
- Ambient audio
- Daily task management

PHASE 09 — ELIO AI

- Gemini backend
- Apple Foundation Models
- Text chat
- Voice interaction
- Expense extraction
- Personal memory
- Morning briefing
- Evening briefing
- Spending coaching
- AI-powered action confirmations

PHASE 10 — Intelligent Data Entry

- Receipt camera
- Vision OCR
- Statement imports
- CSV import
- Duplicate detection
- Transaction reconciliation

PHASE 11 — Investment Research

- Market provider architecture
- Verified financial sources
- Watchlists
- Country-based research
- Investment education
- Historical comparison
- Price alerts
- Business opportunity research

PHASE 12 — Apple Ecosystem

- App Intents
- Siri
- Home Screen Widgets
- Lock Screen Widgets
- Dynamic Island
- Live Activities
- Optional watchOS companion

PHASE 13 — Commercial Preparation

- StoreKit 2
- Subscription architecture
- Privacy controls
- Account deletion
- Data export
- Compliance review
- Accessibility

PHASE 14 — Infrastructure

- Railway configuration
- GitHub Actions
- Migration automation
- Infrastructure validation
- Deployment documentation
- Environment setup

PHASE 15 — Final QA

- Automated tests
- Full application build
- Backend production build
- Simulator validation
- Screenshot review
- Performance testing
- Security review
- Documentation
- TestFlight readiness

Continue from one phase to the next automatically.

Do not deliver only Phase 01.

When major development requires multiple sessions,
save durable progress checkpoints and a complete
continuation plan inside the repository.

============================================================
52. REQUIRED DOCUMENTATION
============================================================

Maintain:

README.md
PRODUCT_REQUIREMENTS.md
IMPLEMENTATION_STATUS.md
FEATURE_MATRIX.md
ARCHITECTURE.md
DESIGN_SYSTEM.md
DATABASE_SCHEMA.md
FINANCIAL_FORMULAS.md
AI_ARCHITECTURE.md
AI_PROMPTS.md
API_DOCUMENTATION.md
OFFLINE_SYNC.md
HEALTHKIT_SETUP.md
EMAIL_SETUP.md
GEMINI_SETUP.md
RAILWAY_DEPLOYMENT.md
ENVIRONMENT_SETUP.md
PRIVACY_AND_SECURITY.md
TESTING.md
TESTFLIGHT_SETUP.md
ASSET_MANIFEST.md
KNOWN_LIMITATIONS.md
NEXT_STEPS.md

Include exact instructions for:

- Opening the Xcode project
- Running the backend
- Starting local PostgreSQL
- Configuring development credentials
- Running database migrations
- Running the simulator
- Running automated tests
- Connecting iOS to the local backend
- Configuring Railway
- Configuring email verification
- Configuring Gemini
- Enabling Apple capabilities
- Configuring signing
- Testing on physical devices
- Preparing a TestFlight build

============================================================
53. DEFINITION OF DONE
============================================================

A feature is complete only when:

1. Its interface exists.
2. Its actual business behavior is implemented.
3. Its persistence works.
4. Input validation exists.
5. Loading states exist.
6. Error states exist.
7. Appropriate empty states exist.
8. Relevant permissions are handled.
9. Required backend integration exists.
10. Appropriate automated tests pass.
11. Navigation is functional.
12. Documentation is updated.

Never substitute a static demonstration screen
for a requested working feature.

Before final delivery:

- Review every requirement in this prompt.
- Compare against FEATURE_MATRIX.md.
- Identify missing functionality.
- Implement remaining achievable functionality.
- Rebuild.
- Retest.
- Inspect screenshots.
- Refine design.
- Resolve errors.
- Update documentation.

Provide an honest final report containing:

- Implemented features
- Verified features
- Screenshots
- Build results
- Test results
- Database migration results
- Backend status
- Railway readiness
- Required credentials
- Remaining hardware verification
- Remaining external dependencies
- Any limitations

============================================================
54. FINAL EXECUTION DIRECTIVE
============================================================

Treat LIVORA AI as a flagship premium product that
could eventually launch internationally on the
Apple App Store.

The quality of the application should be exceptional.

The interface must feel handcrafted, calm,
beautiful, technically precise and deeply personal.

Prioritize native iOS interaction quality.

Make the user excited to open the application
every morning.

The user should enjoy recording an expense,
completing a habit, checking a financial goal
and reviewing daily progress.

Invest particular attention in:

- Cinematic environments
- Native Liquid Glass
- Premium interaction sounds
- Satisfying haptic feedback
- Smooth animations
- Visual hierarchy
- Financial correctness
- Privacy
- Offline reliability
- Personalization
- AI accuracy
- Long-term maintainability

Use your independent engineering judgment to
improve implementation details.

Preserve the approved architecture and product scope.

Do not unnecessarily reduce requirements.

Do not stop at a basic MVP.

Do not stop after writing a plan.

Do not create empty features simply to satisfy
the feature list.

Keep working until every technically achievable
requirement has been implemented and verified.

Do not publish externally, spend money, purchase
services or perform destructive production actions
without explicit authorization.

Start by inspecting the project and development
environment.

Then create your implementation plan and immediately
begin building LIVORA AI.

BEGIN IMPLEMENTATION NOW.