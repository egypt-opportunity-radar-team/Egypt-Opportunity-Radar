# Egypt Opportunity Radar — Change Log

**قراءة السجل:** البنود السابقة تسجل مراحل وسيطة وقت تنفيذها، وليست كلها وصفًا للنسخة الحالية. أي بيان قديم عن بقاء قواعد التصنيف أو Shortlist أو SQL غير متزامنة تم تحديثه لاحقًا. المرجع النهائي الملزم هو قسم **Final whole-project alignment — 28 November 2026** في نهاية الملف.

**Scope:** Updated the Python and SQLite analysis notebooks. Source CSV files, the SQLite database, and its permanent schema were not changed.

| Issue found | Change applied | Why it matters | Result / interpretation |
|---|---|---|---|
| SQL and Python could rely on different or fixed class limits. | Both notebooks now calculate Jenks boundaries from `log1p` of four-year average imports. SQL receives the calculated boundaries at run time. | A refreshed dataset should recalculate its own class limits. | Current classes: Big 2,118; Mid 1,842; Small 318. |
| The legacy SQLite view still contains old fixed `size_tier` limits. | The SQL notebook explicitly documents the legacy field and does not use it for analysis. Analytical classes are recalculated from `products`. | Avoid changing the database or schema while preventing old thresholds from affecting the results. | Active Python/SQL analysis uses dynamic limits. The old view/schema definition remains untouched. |
| Spearman samples and measures were not aligned across notebooks. | Both notebooks use the four-year average and the same export/import ratio, separately within each class, without the old arbitrary USD cut-off. | Comparable samples and definitions are required for meaningful validation. | Spearman sample sizes and statistics match by class. |
| ISIC4 output appears on multiple linked HS6 product rows. | Preserved the product-link weighted view with an explicit label; added a distinct-industry view and deduplicated ISIC4 lists by class and globally. | The repeated value is valid industry evidence, but it must not be described as separate product-level output or summed as unique industries. | 88 distinct industries globally; 216 industry-class memberships because some industries link to more than one class. Imports exceed local output for 28 Big, 27 Mid, and 16 Small industries with valid flags. |
| Supplier shares are sparse and unevenly distributed across classes. | Impute missing shares only from the observed mean within the same class; include imputed shares in class-separated exposure estimates; keep missing countries under `Unknown supplier`. | A pooled average would transfer evidence between unlike classes, and a missing country must not be attributed to a named supplier. | 135 observed shares, all Big; 1,983 Big shares imputed; Mid 1,842 and Small 318 remain unavailable. No exposure is invented for classes without observed shares. |
| The old import-dependence field could be over-interpreted. | Kept `import_dependence_pct`, clarified it as Import Share of Recorded Trade, and added 2025 and four-year-average trade balances for context only. | The old ratio is based on recorded imports and exports, not a direct measure of domestic demand. | The previous indicator remains; the new trade-balance fields do not enter the score. |
| The model needed a separate local-production signal. | Added `local_production_share_proxy_pct = 100 / (1 + isic4_imports_to_local_output_ratio)` at 10%; retained absolute linked-industry output at 20%. | Local industry output and the import/output ratio describe different evidence. | The local-production weight remains 30% total. The new proxy is explicitly described as ISIC4-level, not direct HS6 production or domestic market share. |
| CAGR cannot represent growth from a zero starting value. | Added a labeled zero-base proxy using the annualized increase relative to the positive 2022 median within the same class; shrink its percentile halfway toward 50. | It retains a growth signal without pretending CAGR can be calculated from zero. | Import growth: 3,924 CAGR, 211 proxy, 143 not calculable. Export growth: 2,526 CAGR, 576 proxy, 1,176 not calculable. |
| Evidence confidence needed observable, balanced rules. | Documented source reliability, mapping, directness, coverage/time relevance, and limitations rules with weights 30/30/25/10/5. | The index should reward documented evidence and its quantity without treating missing data as proof that an opportunity is poor. | Mean 84.46/100; range 68.49–86.00. It is an evidence index, not a probability of success. |
| Sector memberships can overlap. | Built unique HS6 lists by sector and a deduplicated global union; verified pair uniqueness. | Sector counts can overlap and must not be summed as unique products. | 1,678 links; 1,653 unique HS6 products; 25 products belong to more than one sector; zero duplicate sector-HS6 pairs. |
| Output formatting and acceptance checks were incomplete. | Added compact USD display formatting, trade-balance checks, score bounds, weight checks, HS6/list uniqueness checks, SQLite integrity and foreign-key checks. | Display should be readable without altering source values, and each notebook should prove its core outputs are internally consistent. | Both notebooks execute from a clean kernel; all final acceptance checks pass. |

## Cross-notebook validation

- Python and SQL both return 4,278 unique in-scope manufactured HS6 products.
- Product classes, import/export scores, ranks, evidence-confidence scores, growth methods, trade balances, Spearman results, Mann–Whitney results, supplier class summaries, and deduplicated sector/industry lists match.
- Product-level score comparisons are equal within `1e-7`; supplier exposure totals differ only by less than one hundred-thousandth of a USD due to SQLite numeric arithmetic.
- SQLite `integrity_check` returns `ok`; `foreign_key_check` returns no rows; the connection remains read-only.

## Not changed

- Source CSV files and their values.
- SQLite database tables, rows, columns, indexes, relationships, and views.
- `sql/01_create_schema.sql` and other original project reference files.
- The original reference notebook and non-conflicting project documents.

**Historical note from this earlier checkpoint:** The existing `v_products_with_flags.size_tier` expression still contained old fixed limits at that time. This was superseded in the final whole-project alignment: active SQLite and MySQL views no longer contain `size_tier`, and the score output from Python is the shared source.


## Final preservation and interpretation audit

| Review finding | Correction | Location |
|---|---|---|
| The Python reference path contained a modified analysis copy instead of the original 59-cell notebook. | Restored the exact original Python notebook, preserved the preceding 120-cell revised notebook, and preserved the earlier SQL notebook separately under `reference/`. | `reference/Original_Python_Notebook.ipynb`; `reference/Previous_Revised_Python_Notebook.ipynb`; `reference/Original_SQL_Analysis_Notebook.ipynb` |
| The Section 1 summary overstated completeness of all project data. | Clarified that trade fields are complete while supplier and local-production evidence remain incomplete. | Python Notebook — Section 1 summary |
| The Q4 narrative treated the Big reliable-growth median as typical growth for all classes. | Clarified that 2.95% applies to the 823 Big products meeting the observed-data reliability rule; Mid and Small have no qualifying products. | Python Notebook — Q4 |
| The Q6 narrative understated the share of industries where imports exceed local output. | Replaced the old one-third statement with class-specific counts and ratios: 28/64 Big, 27/61 Mid, and 16/40 Small. | Python and SQL Notebooks — Q6 |
| The Q8 result explanation was accidentally placed under the shortlist output with text about scoring. | Replaced it with the actual 168-product result and clarified why Mid and Small are zero under the strict exploratory filter. | Python Notebook — Q8 |
| Q9 wording implied confirmed product-level gaps, while its calculation measured reliable linked industry data. | Renamed the question and explained that linked industry data does not prove a product-level gap. | Python Notebook — Q9 |
| Q10 omitted classes with no uncovered candidates or displayed them as missing. | Added explicit zero rows for all product classes and acceptance checks for the three-class summary. | Python and SQL Notebooks — Q10 and final validation |
| Reliable-growth reporting could use imputed values if future source data contained NULLs. | Kept the approved 1m/10m thresholds tied to original observed imports, so imputed values cannot create a reliable-growth flag. | Python Notebook — Section 2.4 |

The original source files and database were not changed. The active notebooks remain the two final analysis notebooks; the archived notebooks are retained for provenance, not as alternative current results.

## Final preservation and interpretation audit

| Review finding | Correction | Location |
|---|---|---|
| The Python reference path contained a modified analysis copy instead of the original 59-cell notebook. | Restored the exact original Python notebook, preserved the preceding 120-cell revised notebook, and preserved the earlier SQL notebook separately under `reference/`. | `reference/Original_Python_Notebook.ipynb`; `reference/Previous_Revised_Python_Notebook.ipynb`; `reference/Original_SQL_Analysis_Notebook.ipynb` |
| The Section 1 summary overstated completeness of all project data. | Clarified that trade fields are complete while supplier and local-production evidence remain incomplete. | Python Notebook — Section 1 summary |
| The Q4 narrative treated the Big reliable-growth median as typical growth for all classes. | Clarified that reliable-growth statistics are separate from all calculable CAGR summaries and tied to original observed values. | Python Notebook — Q4 |
| Q6 and Q7 result narratives repeated fixed output values. | Rewrote them to interpret live class tables rather than duplicating data-dependent numbers in static text. | Python Notebook — Q6–Q7 |
| The Q8 result explanation was accidentally placed under the shortlist output with text about scoring. | Replaced it with the meaning of the strict exploratory filter and its zero-count classes. | Python Notebook — Q8 |
| Q9 wording implied confirmed product-level gaps, while its calculation measured reliable linked industry data. | Renamed the question, explained the distinction, and added a complete class-by-status grid with explicit zero rows. | Python and SQLite Notebooks — Q9 |
| Q10 omitted classes with no uncovered candidates or displayed them as missing. | Added explicit zero rows for all product classes and count-reconciliation checks. | Python and SQLite Notebooks — Q10 |
| Final validation did not check Evidence Confidence weight arithmetic or Q9 class coverage. | Added checks for confidence weights and Q9 class/status coverage and count reconciliation. | Both Notebooks — Final Validation |
| The old notebook builder could overwrite the Python notebook with the SQL notebook. | Replaced the copy operation with a non-destructive presence check. | `build_notebook.py` |
| Project documentation contained earlier score weights, old class counts, or implied the historical MySQL script matched the active notebooks. | Updated current paths, weights, counts, dynamic classification, and marked the then-unrevised MySQL script as a historical reference at that checkpoint; the final alignment later updated the active script. | `README_AR.md`; handoff and mapping docs; `SCHEMA_EXPLANATION_AR.md`; `sql/02_analysis_queries.sql` |
| Supplier Risk could be read as a general geopolitical or country-risk measure. | Clarified that it measures concentration in the main supplier share only. | Both Notebooks — Import Substitution Score |

The original source files and database were not changed. The active notebooks remain the two final analysis notebooks; the archived notebooks are retained for provenance, not as alternative current results.

**Scope note at that checkpoint:** The then-existing MySQL query file and historical PDFs had not been executed. The final whole-project alignment later updated the active MySQL script, but a live MySQL server remained unavailable for execution testing.


## Final validation record

- Clean-kernel execution before the final incremental restoration: Python 28/28 then-current code cells completed; SQLite SQL 26/26 then-current code cells completed, with no notebook execution errors.
- Acceptance checks before the final incremental restoration: Python 24/24 then-current checks passed; SQLite SQL 17/17 then-current checks passed.
- Product-level parity: all 4,278 HS6 products matched on class, Import Substitution components and final scores, Export Capability components and final scores, Evidence Confidence components and final scores, and within-class ranks. Floating-point differences in intermediate share values were below `1e-7` and missing values occurred on the same rows.
- Statistical parity: Spearman by class and Mann–Whitney by class had matching sample sizes, statistics, and p-values in both notebooks.
- Synthetic method checks: the class-year median, same-year overall fallback, zero preservation, and zero-base growth proxy were tested independently because the current source contains no missing trade values.
- Database safety: SQLite `integrity_check` returned `ok`, `foreign_key_check` returned no rows, and the connection stayed in read-only query mode.
- Scope limitation at that earlier checkpoint: the MySQL script and older PDF guides had not been executed or updated. The final whole-project alignment below supersedes that intermediate scope. No live MySQL server test is claimed.


## Final incremental revision — 28 November 2026

The approved changes below were applied to the latest previously delivered Python and SQLite notebooks, not to the uploaded original `Final.ipynb`. The source database and source CSV files remain unchanged.

| Finding | Change applied | Why it is useful | Result / interpretation |
|---|---|---|---|
| The original notebook had useful overall views that were not fully represented by class-only summaries. | Restored the overall annual import/export view in Q1 and overall four-year concentration in Q2, while retaining class-level views. | The project needs both the national picture and comparisons between Big, Mid and Small. | Overall imports, exports and trade gap can be read by year; the overall concentration counts products against the total manufactured-import pool. |
| The original fastest-grower and local-industry lists were useful but needed the current methodology. | Restored the overall top-five reliable import growers in Q4 and the top-eight distinct reliable ISIC4 industries in Q6. | These tables turn broad summaries into traceable examples without reverting to outdated filters or duplicated industries. | Q4 uses the approved observed-data reliability rule; Q6 counts each ISIC4 once in its global list. |
| The original overall official-list coverage result was not explicit enough. | Added a weighted overall government / IMC / either-list coverage summary in Q7. | A project-level coverage result should be weighted by import value, not the simple average of class percentages. | Either-list coverage counts each unique HS6 once, even where sector memberships overlap. |
| The original opportunity map had value, while the current shortlist table alone did not show the full distribution. | Restored the Q8 scatter plot using the existing exploratory filter: 2025 imports at least $50M and export/import ratio below 0.10. | A map makes the two-dimensional filter easier to inspect. | The chart is explicitly exploratory; it does not replace either final Score ranking. Background display filtering and axis clipping are visual only. |
| Import-size outlier review was present in the original but not fully retained in the revised workflow. | Added class-specific IQR flags for log1p four-year average imports, import growth and export growth. | It preserves the original review purpose while using the current four-year classes. | Flags identify values for review only; no trade values or products are deleted or changed. |
| Spearman calculations and some explanations were repetitive or misleading. | Kept one matrix and one focused significance test, removed the duplicate bivariate calculation, and corrected correlation / Mann–Whitney interpretations. | Each calculation should serve one clear purpose, and p-values must be interpreted within their own class. | Small has a statistically significant Mann–Whitney result at 0.05 in the current data; this is a distribution difference, not causality or an investment verdict. |
| Small and Mid USD values and tiny p-values could look like zero after rounding. | Added compact USD and scientific p-value display formats. | Display formatting must not hide valid values. | Original numeric values are retained; only their display format changes. |
| Score weights were visible but their origin and derivation were not fully documented next to the calculations. | Added a weight provenance section, a single set of weight dictionaries, calculated export normalization, and weight-sum checks in both notebooks. | Readers need to know which percentages were agreed design choices and which were mathematically normalized. | Import Substitution and Evidence Confidence weights are agreed design choices; Export Capability weights are the remaining 30/20/10/10 divided by 70 after removing the unavailable 30% global-demand component. No model is claimed to have learned these weights from data. |
| Some calculation variables were unused or repeated. | Removed the overwritten early CAGR calculation and unused export `import_columns`; retained `local_gap_reliable` because Q9 uses it. | Remove genuine duplication without removing useful analysis or traceability. | The method-aware original/prepared growth calculation remains, and Q9 uses one shared reliability flag. |
| Some newly inserted analysis cells lacked a clear interpretation directly after the output. | Added Arabic result explanations immediately after the relevant Python and SQL cells. | The notebook follows the agreed problem/solution/result teaching structure. | Each restored output explains what it shows and what it does not prove. |

### Final notebook state after this revision

- Python Notebook: 149 total cells, 35 code cells.
- SQLite SQL Notebook: 131 total cells, 33 code cells.
- Python final acceptance checks: 30/30 passed.
- SQLite SQL final acceptance checks: 22/22 passed.
- Clean-kernel execution: all 35 Python and 33 SQLite SQL code cells completed without errors.
- Analysis parity: Q1 annual totals, Q2 overall concentration, Q4 top-five list, Q6 top-eight distinct industries, Q7 weighted overall coverage, Spearman, Mann–Whitney, outlier counts and Q8 candidate count matched between Python and SQL.
- Score parity: all 4,278 HS6 products matched on product class, both score results, Evidence Confidence, and within-class ranks; maximum score differences were below `1e-7`.
- Code comments: 66 Python and 55 SQL comments checked (including embedded SQL comments); all use lowercase wording and contain 3–10 words.
- Database: read-only execution; `integrity_check` returned `ok`; `foreign_key_check` returned no rows.

**Weight provenance:** Import Substitution weights began as 30/30/20/10/10. The original 30% local-production weight was split into 20% absolute linked-industry output and 10% local-production-share proxy, leaving the other weights unchanged and preserving 100%. Export Capability began with raw weights 30/20/10/10/30, where 30 represented global demand; because no global-demand data is available, that component was removed and the remaining 70 was normalized to 100% (42.86/28.57/14.29/14.29). Evidence Confidence uses a declared rubric of 30/30/25/10/5 to emphasize source, mapping and directness while keeping the missing-data limitation factor modest. These are design choices, not statistically learned weights.


## Python score-first restructuring — 28 November 2026

**Scope:** This update was applied to the latest previously delivered Python notebook (`notebooks/egypt_opportunity_radar_notebook_v2.ipynb`), not to `reference/Original_Python_Notebook.ipynb`. The SQLite SQL notebook and source database were not changed in this Python-only update. This section supersedes earlier Change Log statements describing Q8 as the active Python 50M / 0.10 shortlist.

| Problem | Solution applied | Why | Result / interpretation |
|---|---|---|---|
| The score models appeared late and were not visibly driving the shortlist. | Moved the weight definitions, score methodology and score calculations before Q1–Q10, after the required source features were prepared. | The scores are the project's priority mechanism and should be established before candidate analysis. | Scores are calculated first and reused in product ranking, both priority lists, Q8 score map, Q9 local-evidence review and Q10 official-list gap review. |
| The old Python shortlist used fixed $50M imports and 0.10 export/import ratio cutoffs. | Replaced the operational Python shortlist with two separate within-class rules: upper quartile of Import Substitution or upper quartile of Export Capability. The union is the review pool. | Fixed monetary and trade-ratio filters were not derived from the approved score criteria. | 1,771 products enter the review pool: 864 Big, 776 Mid and 131 Small. This is a relative priority pool, not an investment feasibility verdict. |
| A combined score could blur the two distinct project goals. | Kept Import Substitution and Export Capability as separate scores and separate rankings; did not create a third combined score. | Import replacement and Egyptian export capability answer different questions. | A product may be prioritized by either model or both; `shortlist_type` identifies the reason. |
| Evidence Confidence could be mistaken for a pass/fail filter. | Displayed Evidence Confidence beside both scores and did not use it to automatically exclude products. | Missing evidence should be visible, not silently treated as proof that the product lacks opportunity. | Teams can inspect the evidence strength for each priority without changing the score-based selection rule. |
| Long code cells were difficult for beginners to follow. | Split the long Jenks, Mann–Whitney, annual trade and concentration procedures into short sequential cells with explanatory Markdown between them. | Each computational step should be inspectable and teachable. | Python now has 366 cells, including 91 code cells; the longest code cell is 25 lines. Every code cell is preceded by a problem/solution explanation and followed by a result interpretation. |
| Weight definitions could drift between the explanation and calculation. | Kept one dictionary per score model and used those dictionaries in component aggregation and weight validation. Added a provenance explanation for every model. | The documented weights must be the actual weights used by the code. | Import Substitution and Evidence Confidence weights remain declared design choices; Export Capability weights are the retained 30/20/10/10 weights normalized by 70 after removing unavailable global demand. All three totals equal 100%. |
| Refactoring could unintentionally change the score outputs. | Compared old and new Python score tables by HS6 for all 4,278 products, including component totals and ranks. | The requested change was structural and shortlist-related, not a recalibration of existing scores. | Maximum absolute differences in Import Substitution score, Export Capability score, Evidence Confidence and both ranks were all 0. The shortlist changed intentionally because its rule changed. |

### Python validation after restructuring

- Clean-kernel execution: all 91 Python code cells completed without errors.
- Acceptance tests: 25/25 passed.
- Score and rank parity with the immediately preceding Python notebook: all 4,278 products matched exactly; maximum absolute difference was 0.
- Product-level shortlist uses unique HS6 codes and the union of the two independent model priorities.
- No third combined score is created.
- Source CSV files, SQLite database, schema, existing table relationships and SQL notebook were not modified.

**Important scope difference:** The SQLite SQL notebook remains the preceding version and still contains its earlier exploratory Q8 filter. Do not describe the new Python score-based shortlist as already implemented in SQL. The Python notebook is the current implementation of the score-first shortlist until SQL is separately updated and retested.


## Final whole-project alignment — 28 November 2026

**This section is the authoritative description of the current project.** Earlier entries record intermediate revisions. Where an earlier entry says that the SQLite notebook, MySQL scripts, or database views still used the old shortlist or class rules, that statement describes an earlier snapshot and is superseded by this final alignment.

### 1. One source of truth for classes, scores, and priorities

| Active component | Current responsibility | Alignment rule |
|---|---|---|
| `notebooks/egypt_opportunity_radar_notebook_v2.ipynb` | Calculates four-year features, dynamic Jenks classes, all three score outputs, within-class ranks, and the score-based review shortlist. | The authoritative calculation source. |
| `data/sql_ready/analysis_product_scores.csv` | One row per eligible HS6, including classes, scores, ranks, priority flags, evidence flags, supplier imputation status, and growth methods. | Shared product-level output read by SQLite SQL and MySQL SQL. |
| `data/sql_ready/score_model_weights.csv` | Records the exact component weights used by Python. | Shared weight audit read by SQLite SQL and MySQL SQL. |
| `notebooks/Egypt_Opportunity_Radar_SQL_Analysis.ipynb` | Reads the shared score and weight files, then repeats the project questions using SQLite. | Does not independently redefine the scores or shortlist. |
| `sql/02_analysis_queries.sql` | Loads the same two Python exports into MySQL temporary tables and runs Q1–Q10. | Does not independently recalculate class thresholds, score weights, or shortlist membership. |
| `sql/01_create_schema.sql` | Creates source tables and evidence/scope views. | Views do not contain dynamic class, score, growth-reliability, or shortlist rules. |
| `sql/03_import_csv_TEMPLATE.sql` and `prepare_sql_data.py` | Prepare and import source tables only. | They do not create a second shortlist or score calculation. |

### 2. Retired rules and the few named policies that remain

- The former shortlist condition based on 2025 imports of at least `$50M` and an export/import ratio below `0.10` is retired. It is not an active filter in either notebook, any SQL script, the active database views, or the preparation script.
- The former size classes based on 2025 thresholds of `$1M` and `$10M` are retired. Big, Mid, and Small are recalculated by Jenks Natural Breaks on `log1p` of four-year average imports.
- The approved `growth_reliable` policy remains deliberately separate: observed imports in 2022 must be at least `$1M` and observed imports in 2025 at least `$10M`. It is used only for the fastest-five reliable import-grower report. It does not filter the score shortlist, the class definitions, Spearman, Mann–Whitney, or the all-calculable growth summaries.
- The IQR multiplier remains `1.5`, applied independently within Big, Mid, and Small. Outlier values are flagged, not removed.
- `SHORTLIST_TOP_QUARTILE = 0.75` remains the declared relative review rule. A product enters the review list if it is in the upper quartile of either Import Substitution or Export Capability within its own class. Ties at the cutoff can make a class list larger than exactly 25%; no fixed number of shortlist products is expected.
- Import Substitution and Export Capability remain separate scores and rankings. Evidence Confidence is shown alongside them and is not an exclusion gate or a third ranking.

### 3. Storytelling order and question coverage

Both active notebooks now follow the same analytical story:

1. Define the project, data sources, and what each source can prove.
2. Validate the records, define the manufactured-product scope, calculate four-year measures, handle missing values, growth, suppliers, and descriptive/statistical checks.
3. Explain the score weights, calculate the three evidence/score outputs, rank products within each class, and create the score-based review list.
4. Answer Q1–Q5 about the national trade picture, concentration, product-family deficit, growth, and supplier exposure.
5. Answer Q6–Q10 about industry-level local-production evidence, official-list coverage, score priorities, local-evidence quality for priority products, and priority products outside both official lists.
6. Close with findings, limitations, and final validation.

Python Q9 now has an explicit question heading and a product-level examples table for priority products whose local-industry evidence is limited or missing. SQLite Q8 highlights score-shortlisted products in the score map. SQLite Q9 shows all class/status combinations, including zero counts, and lists examples needing local-evidence review. MySQL Q9 and Q10 also return all three classes with explicit zero rows where no products are present.

### 4. Supporting documentation and historical files

- `README_AR.md`, `SCHEMA_EXPLANATION_AR.md`, `docs/SCHEMA_EXPLANATION_AR.md`, `docs/DATASETS_AND_COLUMNS_AR.md`, `docs/NOTEBOOK_TO_SQL_MAP_AR.md`, and `docs/PROJECT_SCOPE_AND_HANDOFF_AR.md` were aligned to the active methodology.
- The historical count of 168 products from the retired exploratory filter is labelled historical only; it is not a current acceptance target.
- PDFs in `الشرح/` are retained as older teaching/reference material. They are not the authority for current shortlist or score methodology; use the active notebooks, `sql/` scripts, current documentation, and this final alignment section.
- Files under `reference/` are preserved as historical source/revision snapshots and are intentionally not rewritten as active notebooks.
- The original source CSV values and permanent SQLite tables, columns, keys, indexes, and relationships remain unchanged. SQLite view definitions were updated to remove the old class and shortlist logic; no permanent score columns were added.

### 5. Final validation for this alignment

- Python: 378 total cells, including 96 code cells; all 96 code cells executed from a clean kernel with no execution errors. The longest code cell is 27 lines. The displayed Python final acceptance table contains 25 checks, all `True` (25/25).
- SQLite SQL: 228 total cells, including 63 code cells; all 63 code cells executed from a clean kernel with no execution errors. The longest code cell is 40 lines. The displayed SQL final validation table contains 11 checks, all `True` (11/11).
- Product-level output: 4,278 unique HS6 products. Current score shortlist: 1,771 products — Big 864, Mid 776, Small 131.
- Score CSV and MySQL temporary-table definition: 30 columns match in order; the MySQL `LOAD DATA` list also contains 30 entries. The model-weight CSV matches the three-column weight table.
- SQLite database: `integrity_check` returns `ok`; `foreign_key_check` returns no rows; active views contain no `size_tier`, `candidate`, or fixed shortlist expressions; the notebook connection is read-only.
- Comments and teaching structure: 113 Python comments and 62 SQLite SQL notebook comments are lowercase English with 3–10 words; every code cell has preceding and following Markdown explanation. The three MySQL SQL scripts and `prepare_sql_data.py` comments were checked against the same comment rule.
- MySQL scripts: statically checked for balanced quoting/parentheses, shared CSV column alignment, and use of the new priority flags. The product-score table, score CSV, and LOAD DATA mapping all contain 30 matching fields; the weight table and CSV contain three matching fields. A live MySQL server was not available, so no live MySQL execution is claimed.


## 2026-11-28 — Storytelling order only

**طلب التعديل:** إعادة ترتيب الدفترين كسرد منطقي من سؤال المشروع إلى البيانات، ثم الأدلة، ثم تطبيق الدرجات، فالـShortlist والاستنتاجات، من دون تعديل أي كود أو معادلة أو نتيجة.

**ما تم:**
- Python: فصل إعلان قواعد الأوزان عن تطبيق الدرجات. تظهر الأوزان بعد تجهيز البيانات وقبل عرض الأدلة؛ وتنتقل حسابات الدرجات الفعلية إلى ما بعد Q1–Q7 وقبل Q8–Q10.
- Python: نقل دوال النمو المساعدة إلى بداية مرحلة النمو بعد تحديد الفئات.
- SQLite: قراءة الأوزان قبل استعراض الأدلة، وتأجيل تحميل درجات المنتجات والتحقق من الـShortlist إلى ما بعد Q1–Q7 وقبل Q8–Q10.
- إضافة فهرس قصصي وانتقالات توضح بداية كل فصل ونهايته والعلاقة بينه وبين الفصل التالي.
- تحديث README وخريطة Python/SQL لتطابق ترتيب القصة.

**حماية الكود:** تمت مقارنة جميع مصادر خلايا الكود قبل وبعد الترتيب. عدد ومحتوى خلايا الكود لم يتغيرا: Python 96 خلية، وSQLite SQL 63 خلية. التغيير اقتصر على ترتيب الخلايا وتحرير خلايا Markdown وإضافة انتقالات سردية.

**التحقق:** أُعيد تشغيل Python وSQLite من البداية بعد الترتيب. نجحت 96/96 خلية كود في Python و63/63 في SQLite، دون أخطاء. كل خلية كود لها شرح Markdown قبلها وبعدها.


## 2026-11-28 — Simplified BASE_DIR paths and MySQL Workbench diagnosis

- Removed the path-generator script, generated Workbench folder, and extra path setup guide after the user clarified that only a simple `BASE_DIR` was needed.
- Python and SQLite notebooks now use `BASE_DIR = Path.cwd().resolve()` and move one folder up only when the current folder does not contain `data`. Open Jupyter from the project root or its `notebooks` folder.
- `prepare_sql_data.py` uses `BASE_DIR = Path(__file__).resolve().parent`, so it works regardless of the terminal's current folder.
- MySQL `LOAD DATA LOCAL INFILE` paths use one replaceable `__PROJECT_BASE_DIR__` prefix. This is not dynamically resolvable from SQL because MySQL resolves LOCAL paths on the client side relative to the client's invocation directory, not the opened SQL file.
- Added a MySQL server-version check to the analysis script. Its CTE (`WITH`) and window-function syntax requires MySQL Server 8.0 or newer. Workbench is only the client; it does not add CTE support to an older server.

No analytical code, weights, score formulas, shortlist rules, or data values were changed in this path correction.


## Final path and Workbench correction

| Problem | Solution | Reason |
|---|---|---|
| The previous path response added a generator and placeholders that were not requested | Removed the generator workflow and set one explicit `BASE_DIR` to `D:\\Egypt-Opportunity-Radar-Task3` in both notebooks | The user wants to extract the project to D and press Run without editing paths |
| MySQL Workbench scripts contained `__PROJECT_BASE_DIR__` placeholders | Replaced every placeholder with the full `D:/Egypt-Opportunity-Radar-Task3` path | Workbench can load the CSV files directly from the stated folder |
| MySQL analysis used CTE `WITH` and window functions | Rewrote the Workbench analysis with temporary tables and subqueries | Avoid CTE support dependency and the reported syntax issue near `WITH` |
| MySQL schema used the MySQL 8-only default collation | Changed to `utf8mb4_unicode_ci` | Keep the schema compatible with MySQL 5.7+ |
| Workbench required running three SQL files separately | Added `sql/00_RUN_ALL_IN_WORKBENCH.sql` in schema, import, analysis order | One script can run the complete SQL workflow |


## D-drive ready-run correction

| Problem | Solution | Reason |
|---|---|---|
| The previous adjustment added path-generation steps and placeholders | Removed the generator workflow and set `BASE_DIR` directly to `D:\\Egypt-Opportunity-Radar-Task3` in both active notebooks | The requested setup is a fixed D-drive folder with no manual path replacement |
| MySQL import and score scripts contained path placeholders | Replaced them with complete `D:/Egypt-Opportunity-Radar-Task3/...` paths and added a one-file runner | The user can open one SQL file and press Execute |
| MySQL Workbench reported a syntax problem near `WITH` | Removed CTEs and window functions from active Workbench scripts, replacing them with temporary tables and subqueries | Avoid CTE/window syntax dependency in the Workbench query files |
| Old template naming and manual replacement instructions remained | Renamed the active importer to `03_import_csv.sql` and updated project documentation | The SQL file is now configured, not a template |

The all-in-one script is `sql/00_RUN_ALL_IN_WORKBENCH.sql`. It runs schema creation, source CSV reload, score and weight import, then Q1–Q10. `LOCAL INFILE` still needs to be enabled once in the Workbench connection and MySQL server.


## User-requested D-drive setup

- Extract the project to `D:\\Egypt-Opportunity-Radar-Task3`.
- Both notebooks use one `BASE_DIR` set to that exact folder.
- MySQL `LOAD DATA LOCAL INFILE` paths point directly to that folder.
- `sql/00_RUN_ALL_IN_WORKBENCH.sql` performs schema creation, CSV reload, score/weight import, and Q1–Q10 analysis in one run.
- CTE `WITH` and window functions were removed from active MySQL Workbench scripts and replaced with temporary tables/subqueries.
- `LOCAL INFILE` still requires one-time enablement in the Workbench connection and MySQL server; MySQL Server itself was not available for live execution testing in this environment.


## Final path simplification — D drive

| Problem | Final solution | Result |
|---|---|---|
| The previous path-generator workflow added unnecessary steps | Removed the generator script, generated SQL folder, and environment-variable setup | The project now uses one fixed `BASE_DIR`: `D:\Egypt-Opportunity-Radar-Task3` |
| MySQL Workbench SQL contained path placeholders | Replaced them with complete `D:/Egypt-Opportunity-Radar-Task3/...` paths | The user opens `sql/00_RUN_ALL_IN_WORKBENCH.sql` and executes the complete script |
| MySQL Workbench rejected CTE syntax near `WITH` | Rewrote active MySQL scripts using temporary tables and subqueries, without `WITH` or window functions | The active Workbench scripts target MySQL 5.7+ syntax |
| Re-running the CSV import needed a safe repeatable reload | Delete child rows before parent rows, then reload source CSVs | Foreign-key checks remain enabled; no `TRUNCATE` or foreign-key bypass is used |
| Setup instructions implied extra preparation before the packaged Workbench run | Documented that all required CSV and score exports are already included | The packaged master script can run without first regenerating files |

The old generator/placeholder approach is superseded and is not included in the final package. The only one-time Workbench prerequisite is enabling `LOCAL INFILE` for the client connection and server.
