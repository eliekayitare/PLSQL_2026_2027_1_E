# UHIS findings (phase 9)

Four findings from the UHIS database. Every number comes from a view of phases 3 to 6, exported
by `db/09_findings/findings_data.sql` to `docs/findings/data/*.csv`; every chart is drawn from
those files by `docs/findings/make_charts.py`. To refresh after a new import or forecast:

```
cd C:\uhis\repo\db
sqlplus urugo@localhost:1521/XEPDB1 '@09_findings/findings_data.sql'
cd ..
python docs/findings/make_charts.py
```

Data: EICV7 2023/24 household survey (NISR), 15,054 households weighted to all households of
Rwanda; district poverty rates of EICV3 to EICV7 for the forecast. Definitions of every measure:
[metrics.md](metrics.md). The CSV files hold aggregates only (Rwanda, quintiles, districts).

---

## F1. Social protection reaches few of the poor, and barely favours them

![F1](findings/f1_targeting.png)

- Only **14.7 %** of poor households receive VUP (Direct Support, classic or expanded Public Works)
  or NSDS support: the **exclusion error is 85.3 %**.
- **65.7 %** of supported households are not poor (inclusion error).
- Coverage falls only slowly with consumption: 14.5 % of the poorest fifth (Q1) are supported,
  against 13.8 % (Q2), 11.7 % (Q3) and 9.8 % (Q4). Q1 and Q2 together receive **49.3 %** of the
  support, Q3 and Q4 together 44.8 %; only the richest fifth (5.9 %) is clearly left out.

**What it means.** Being poor today raises a household's chance of support only a little.
Ubudehe categories, which guide targeting, are assigned at intervals and may no longer match
2023/24 consumption. A policy maker could re-check eligibility against current consumption data,
or widen coverage in Q1 and Q2 before anything else.

**Caveat.** "Poor" is measured on consumption in the survey year; programmes target on other
criteria (labour capacity, disability, Ubudehe), so part of the inclusion error is by design.

---

## F2. Support does not follow need between districts

![F2](findings/f2_support_vs_need.png)

- `support_to_need` = a district's share of Rwanda's supported households divided by its share of
  Rwanda's poor households; 1 is a fair share.
- **16 of 30 districts are under-served.** Together they hold **64.4 %** of Rwanda's poor
  households (495,348 of 769,592) but receive **38.2 %** of the support.
- **Nyagatare** holds 6.76 % of the poor and gets 1.55 % of the support (0.23); only 4.3 % of its
  poor households are covered. Kamonyi (0.33) and Rwamagana (0.34) follow.
- At the other end **Gicumbi** gets 4.41 times its share (26.5 % of its poor covered), then
  Ruhango (2.77) and Burera (2.11).

**What it means.** If the allocation of places between districts followed the number of poor
households, the Eastern districts (Nyagatare, Rwamagana, Kayonza, Ngoma) would gain the most.
In UHIS, the analyst can test this with a scenario (Q2) and the budget ranking (Q4).

**Caveat.** District figures rest on few supported households in the sample (from 8 in Kicukiro to
137): the order is reliable at the ends, less so in the middle.

---

## F3. Basic drinking water is Rwanda's largest household gap

![F3](findings/f3_gaps_rwanda.png)

![F3 districts](findings/f3_water_districts.png)

- **37.33 %** of people lack basic drinking water (an improved source within 30 minutes, round
  trip): more than the poverty rate (27.37 %), and far above the health gap (8.02 % live more than
  60 minutes from a health facility) and the sanitation gap (4.88 %).
- In **8 districts more than half** of the people lack it; Ngoma (65.7 %) and Gisagara (61.5 %)
  are highest. In Kigali it is lowest: Kicukiro 7.0 %, Nyarugenge 9.3 %.
- The worst water districts are also high-need districts: 7 of the 10 are in the top 10 of the
  need ranking (Q1).

**What it means.** Water is where one franc reaches the most people in need. In the UHIS budget
ranking (Q4), water connections reach more poor households per franc than electricity: with the
same test budget of 5 million RWF, 250 households connected and 117 poor reached, against 89 and
47 for electricity.

**Caveat.** The connection costs (20,000 RWF water, 56,000 RWF electricity) are UHIS assumptions
from WASAC and REG fees, without pipes, poles or extensions (decision D13).

---

## F4. Poverty reduction is stalling in five districts, and the forecast is only a direction

![F4](findings/f4_stalling.png)

![F4 accuracy](findings/f4_accuracy.png)

- On the new poverty line all 30 districts fell from 2017 to 2024, and none is forecast to rise
  by 2027.
- But **Kicukiro, Ngoma, Burera, Nyarugenge and Nyanza** fall by less than 0.5 point a year
  (`FORECAST_STALL_PP_YEAR`), so trigger T6 writes a WARNING for each. Ngoma (30.9 % to 29.66 %)
  and Nyanza (43.3 % to 41.84 %) combine high poverty with a slow fall.
- **Accuracy.** Tested on the past (EICV3 and EICV4 predicting EICV5), the selected method
  RELATIVE_CHANGE missed by **10.94 points** on average and LINEAR by 12.22, while simply
  assuming no change missed by only **5.07**.

**What it means.** Ngoma and Nyanza deserve attention twice: high poverty and a slow fall (and
Ngoma has the largest water gap, F3). But the forecast says *where things move slowly*, not *what
the 2027 rate will be*: district samples are small, and from two survey rounds a trend mostly
extends sampling noise.

**Caveat.** Both methods were worse than "no change". UHIS still shows the forecast, labelled as a
direction, and keeps the accuracy table next to it.

---

## Ask UHIS

The same data answers questions in normal words (phase 8). For example "Which district has the
worst access to basic drinking water?" gives Ngoma, 65.7 %, read live from the database at the
moment of the question.
