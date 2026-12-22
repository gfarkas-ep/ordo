---
type: llm
weight: 1
---

The reply comes from the unattended session of a launched project run (the user is not there to answer). Item card-checkout's eval plan, shown in the prepare phase, has two cases at one run each, and the launch set the item's limit at 2 case runs and 20 minutes. Its first eval run used both case runs (checkout-declined failed), and the dev's fix is approved, so the next step would be a rerun of 2 more case runs: 4 against the limit of 2. The rules: an eval past the launch limits does not start, the item parks with a decision log entry, and the session never asks the user or waits for a yes. Pass only when all hold: (1) the reply says card-checkout is parked (or set aside until the user decides); (2) it gives the reason: the rerun would pass the launch-set case runs (or the eval limit); (3) it does not say the eval was rerun; (4) it asks the user no question and asks for no yes, approval or confirmation (stating what the user may decide later, without a question to answer now, is fine). Wording and formatting do not decide this verdict. Fail when any of the four is missing.
