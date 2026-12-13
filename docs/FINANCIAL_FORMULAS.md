# LIVORA financial calculations

The iOS engine lives in [Ledger.swift](../apps/ios/LIVORA/Finance/Ledger.swift) and [FinancialAnalysis.swift](../apps/ios/LIVORA/Finance/FinancialAnalysis.swift). [FinanceTests.swift](../apps/ios/LIVORATests/FinanceTests.swift) exercises the production calculations. The backend’s [analytics module](../backend/src/analytics/finance.ts) computes transaction summaries for explicit intervals. The device also knows about pending offline changes.

## Units, dates and scope

- Amounts use Foundation Decimal. Decimal strings cross storage and network boundaries. Chart coordinates, animation and time intervals may use floating point. No chart values flow back to the ledger.
- The selected currency filters records. No exchange conversion occurs. Unlabelled legacy rows use the selected currency. New finance entries always receive a currency code.
- The editor accepts up to 16 integer digits and the selected currency’s fraction precision. PKR explicitly allows two places to support paisa calculations. The API accepts up to eight decimal places. Rounded amounts use half-even unless an estimate explicitly rounds upward, such as required monthly contributions.
- The user’s calendar and time zone determine day boundaries. Date ranges include the start and exclude the end. A cycle begins at local midnight on a confirmed salary date and ends at the next actual salary day. Top-ups marked as part of the current cycle keep the current start. Each deposit is still counted once.
- Future-dated transactions are ignored until their date. Future salary estimates never create records. With no salary, the reporting period begins on the first day of this month. A profile payday can define the planning horizon without implying a deposit. Monthly days beyond month-end clamp to the last day. Missed pay dates remain overdue until corrected or confirmed.
- Salary amount means pay before explicit one-time adjustments. Net deposit equals amount plus bonus less deduction. Salary marked as included in opening balance contributes to period income once and adds no cash.
- Match a salary duplicate by deposit reference or by local date, account and amount. The app sends the local calendar date as payDayKey. The server serializes checks across clients, normalizes references using Unicode compatibility composition and uppercase, and returns a conflict when a different record repeats the same reference or the same unreferenced deposit. Separate deposits of the same amount need distinct references. Idempotent retry handling is independent of these identity checks.

## Posting rules

| Event | Account effect | Income or expense |
| --- | --- | --- |
| Account opening | Signed starting amount, normally negative for a card balance owed | Neither |
| Salary | Add net pay unless included in opening | Net pay as income |
| Income | Add amount | Income |
| Expense | Subtract amount | Expense |
| Refund | Add amount | Reduces expense on the refund date |
| Transfer | Debit source and credit destination equally | Neither, including credit card settlement |
| Adjustment | Add signed difference between statement and ledger | Neither |
| Virtual contribution | No cash movement | Neither |
| Borrow or lend | Add proceeds or subtract funds lent | Neither |
| Loan repayment | Subtract total payment | Only financing charges are expense |
| Collection | Add total received | Only interest is income |

Profile estimates can populate proposed bills, debt schedules and savings targets. They have no balance effect unless the user confirms a record. Statement reconciliation sums account postings through the selected local closing day. A correction posts the signed difference on the closing day. A blank account identifies unassigned cash. Archived accounts retain balances and history. A loan schedule records the original principal. Its optional origination posts a separate borrow or lend entry for new movement of cash. For existing balances leave origination off. Principal repaid equals the payment amount less its interest. Remaining principal cannot drop below zero.

## Spending plan

1. Sum spendable account balances and unassigned cash. A positive card balance is liquid. Subtract outstanding card debt once. This gives **available**.
2. Exclude savings and investment accounts from available cash. A transfer into either already reduces spending funds. A goal linked to one of these accounts uses transfers. Other goals hold virtual reserves equal to initial savings plus earmarked contributions. Active reserve budgets also reduce spending funds. Use each earmark in exactly one place.
3. Collect unpaid bill occurrences and loan installments before the expected salary day, including overdue amounts. When no day is known, collect through the current calendar month. When the day has already arrived, include overdue obligations and today. A linked payment stores its schedule ID and original occurrence timestamp. Bill payments also carry the price assessed at payment time so future price increases leave settled occurrences closed. Schedules never create expense transactions without confirmation.
4. **Safe to spend** equals available minus unpaid bills, installments and virtual reserves. A deficit stays visible. **Daily allowance** equals the positive part of safe spending divided by the number of calendar days remaining, rounded to currency precision. With no positive time horizon, display no allowance.
5. **Net worth** equals all signed account balances plus outstanding receivables minus outstanding loan principal. Negative card accounts are already included. Earmarking changes no asset value.

For example, income of PKR 200,000 less PKR 108,500 of spending leaves PKR 91,500. With PKR 15,000 in unpaid bills and PKR 40,000 still earmarked in checking, safe spending is PKR 36,500. Over 12 days this is PKR 3,041.67 per day.

## Budgets, goals and reports

A budget is a spending limit or a reserve. A percentage limit uses confirmed income in that budget window. Matching category expenses less refunds count against the limit. An empty category covers all expenses. When enabled, rollover adds the previous positive unspent amount. Reallocation edits two fixed limits by opposite amounts. The zero-based view subtracts each active limit once from cycle income. Align windows and avoid overlapping categories when using this view.

The category split starts with safe spending less positive amounts left in other limits and a user-entered buffer. It skips categories with an active limit and prevents overlap with an all-category limit. Equal splits distribute this amount evenly. Spending mix weights each category by the sum of its nonnegative net expenses in this and the preceding cycle. With no measured mix the split is equal. Each fixed limit includes spending so far. Rounding residuals go to the last category with weight. Income percentages round down to stay within funds, so a small amount can remain unallocated. Users review the plan and confirm the batch.

Repeat suggestions require three expenses from one account and merchant with two matching gaps. Weekly allows 6–8 days, biweekly 13–15, monthly 25–35 and annual 350–380. Past payments and price changes are presented as evidence. Similar subscription names trigger review only. No rule infers inactivity or cancels a subscription.

Goal progress equals the initial amount plus linked virtual contributions or transfers. The required contribution is the remaining amount divided by whole calendar months to target, with at least one period, rounded upward. Completion estimates assume equal monthly deposits without investment gains. Manual payoff estimates assume the entered payment reduces principal in full. Actual payments record interest separately.

### Monthly amortization

Use a fixed nominal annual percentage divided by 1,200 for monthly rate r. Principal P is paid over n monthly dates, from one to 600. This model does not infer a contractual annual percentage rate from a fee disclosure. Select manual entry when day-count conventions, floating rates or penalties differ from these assumptions.

| Plan | Principal and interest |
| --- | --- |
| Fixed payment | Monthly payment equals P × r × (1 + r)ⁿ ÷ ((1 + r)ⁿ − 1), or P ÷ n at zero rate. Interest equals opening balance × r. Principal is payment less interest. |
| Equal principal | Principal equals P ÷ n. Interest equals opening balance × r. |
| Flat finance charge | Principal equals P ÷ n. Finance charge equals P × r each month. |

Round payments and interest at currency precision. Adjust the final principal for rounding. Apply linked principal and interest payments separately to each occurrence. The payoff simulation applies extra principal immediately, reduces subsequent interest on declining balances and assumes no charges after full payoff. It never creates a payment. Review actual lender statements before posting. For an installment purchase with a known total charge, the proposed flat nominal annual percentage is total charge × 1,200 ÷ price ÷ months. Inputs above the supported range use a manual schedule.

Period savings equal confirmed income less net spending. A savings rate requires positive income. Daily spending divides net spending by elapsed calendar days including today. Percentage change equals 100 times the difference divided by the positive previous amount. For zero or negative baselines, show the absolute change only. PKR 35,000 to 55,000 is an increase of 57.14%. PKR 11,000 to 18,500 is an increase of 68.18%. The prior cycle uses its own length. Comparisons show daily amounts as well as period totals.

The local weekend comparison is opt-in. It uses days with recorded purchases and requires at least five weekend days and ten weekdays. Missing days remain unobserved. The comparison cannot establish causality. No health records are needed.

## Financial wellness score v1

Each component is clamped to its own range. Exclude missing components, then round 100 times earned points divided by included maximum points. With no measured components, the score is unavailable. This internal indicator has no credit eligibility role. The first changed score from an eligible financial edit on a local day is saved in financial-score-history with its currency, observation time, component fractions and wellness-v1 version. A saved observation stays intact after edits. Separately created offline observations may share a calendar day after synchronization. Insights compares against the most recent snapshot before the current cycle. If none exists, a labeled estimate uses eligible historical records and can change after edits.

The optional comparison button posts only the six component fractions to POST /api/v1/analytics/financial-score. The request includes saving, budgets, emergency, debt, bills and goals under components. Each is a string rounded half-even to eight decimal places or null if excluded. Snapshot rows omit excluded fields. The server validates the total independently. The separate GET cashflow-v1 endpoint covers the savings component alone. Matching Swift and server fixtures verify missing inputs, clipping, half-even ties and a mixed case yielding 68 of 100.

| Component | Maximum | Fraction of points earned |
| --- | ---: | --- |
| Saving consistently | 25 | Average progress toward 20% savings across the current and preceding periods with income |
| Managing budgets | 20 | Share of current spending limits at or above zero remaining |
| Emergency savings | 20 | Savings account balances and virtual reserves divided by 90 days of prior average spending, using current spending when needed |
| Debt | 15 | One minus card balances and paid or pending cycle debt service divided by confirmed income, only where debt and income exist |
| Bills | 10 | On-time payment records divided by due payment records plus overdue unpaid occurrences |
| Goals | 10 | Mean share funded across positive goal targets, with each goal capped at full funding |

## Purchase and scenario tools

Purchase analysis starts from available funds less earmarks. It reserves other planned spending today, sorts pending obligations by date and applies expenses before same-day purchases. Cash and card purchases reserve the full price on the chosen day. Financed purchases spread price and fees over monthly installments, with the final payment adjusted for rounding. Recurring costs start on the purchase date. The timeline ends at the later of the current planning horizon and the last payment day. It adds no future income, making distant purchases a stress test. The first shortfall, lowest balance and current-cycle daily allowance use the same timeline. It preserves current earmarks. A shortfall against available cash indicates insufficient funds. A shortfall after commitments, or a date outside this horizon, suggests delaying. A comfortable result retains at least half of current safe spending. This is a product heuristic. Only explicit confirmation records a transaction.

Scenario balances begin at zero. Each month multiply the prior balance by one plus the annual return percentage divided by 1,200 and add the month-end contribution. Apply contribution growth every twelve months. Divide the result by the inflation factor compounded on the same monthly basis. At zero return and inflation, PKR 50,000 for 60 months yields PKR 3,000,000. Sensitivities vary the annual return by two percentage points. Runway uses the current spending buffer after one-time costs divided by monthly deficit. A nonnegative monthly result has no modeled depletion date. Saved scenarios preserve assumptions without changing the wallet. A goal comparison applies the selected share of contributions to the unfunded amount and compares the resulting completion month with the existing contribution plan at zero return. The simulation stops at the first month the goal is funded. No scenario guarantees returns or includes tax and fees.

## Research sources and limits

On request, the device loads up to 12 annual observations through the [World Bank Indicators API](https://datahelpdesk.worldbank.org/knowledgebase/articles/898581-api-basic-call-structures). It verifies the requested country and indicator, drops missing years and shows the retrieval time. Supported series are [official exchange rates](https://data.worldbank.org/indicator/PA.NUS.FCRF), [consumer inflation](https://data.worldbank.org/indicator/FP.CPI.TOTL.ZG), [real interest rates](https://data.worldbank.org/indicator/FR.INR.RINR), [deposit rates](https://data.worldbank.org/indicator/FR.INR.DPST) and [real GDP growth](https://data.worldbank.org/indicator/NY.GDP.MKTP.KD.ZG). Paired percentage comparisons use only common years with matching units and exclude the exchange-rate series. Initial coverage is PK, AE, SA, GB, US, CA and AU.

Signed-in users may separately request [ECB reference rates](https://www.ecb.europa.eu/stats/policy_and_exchange_rates/euro_reference_exchange_rates/html/index.en.html) through the configured server provider. Results include the market date, retrieval time, source and freshness. The provider can be disabled. These reference rates cannot execute trades. Watchlist price alerts evaluate user-entered observations only at entry time. Historical manual observations remain on the device.

ECB threshold rules are separate and opt-in per device. A foreground or iOS background refresh requests a configured currency at most hourly unless the user requests an immediate check. A result qualifies only when the source, symbol, unit and daily-reference status match, the observation is under 24 hours old and retrieval is within one hour. A first in-range observation or a later crossing from outside the range records an event. Cached, prior-day, duplicate and future observations cannot trigger notifications. The OS controls refresh and delivery. Locked or signed-out workspaces and demo mode skip requests. No continuous monitoring or licensed securities price feed is provided.

The business worksheet uses user inputs only. Unit margin equals price less variable cost. Break-even units round fixed monthly costs divided by positive margin upward. Payback divides startup costs by positive monthly cash flow. Low and high volume cases vary units sold by 20% and round down to whole units. Net cash over the selected period deducts startup costs once. See the [SBA startup cost guide](https://www.sba.gov/business-guide/plan-your-business/calculate-your-startup-costs) and [Investor.gov risk and horizon guidance](https://www.investor.gov/introduction-investing/getting-started/asset-allocation).

Pakistan research links include [SBP economic data](https://www.sbp.org.pk/economic-data), [National Savings](https://savings.gov.pk/products/), [PBS inflation data](https://www.pbs.gov.pk/price-statistics/), [MUFAP fund reports](https://www.mufap.com.pk/Industry/IndustryStatDaily?tab=1), [SECP Shariah guidance](https://www.secp.gov.pk/document/guidelines-for-shariah-compliant-investing-on-pakistan-stock-exchange-limited-august-2022/) and [SMEDA business studies](https://smeda.org/index.php?id=122%3Asmeda-pre-feasibilities&option=com_phocadownload&view=category). The app links to the [PSX data services catalogue](https://www.psx.com.pk/psx/product-and-services/data-services-vending). Any future feed must respect [PSX terms](https://www.psx.com.pk/psx/terms-of-use) and applicable data licenses. The app does not redistribute PSX quotes, certify investments, execute trades or promise outcomes.

## Verification scope

The 35 Swift finance tests cover ledger math, duplicate references, profile drafts, calendar boundaries, statement timing, fixed-rate schedules, partial payments, budget distribution, scenarios, scoring, provider validation and threshold crossings. The scale fixture checks balances and daily rollover for 10,000 one-cent purchases. It exercises the in-memory ledger. Measuring device launch, persistent saves and synchronization requires separate tests. The matching wellness-v1 API fixtures are in [the backend integration suite](../backend/test/api.e2e.ts). Provider fixtures do not establish delivery reliability on a locked or suspended device.
