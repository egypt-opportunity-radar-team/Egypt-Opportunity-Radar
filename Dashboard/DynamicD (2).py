# -*- coding: utf-8 -*-
"""
Egypt Opportunity Radar - Streamlit dashboard (5 tabs, 2x2 charts, no-scroll layout, filters in a slide-out sidebar)
@author: Youssef
"""

from pathlib import Path

import numpy as np
import pandas as pd
import plotly.graph_objects as go
import streamlit as st

# ------------------------------------------------------------------ theme
BG, PANEL, BORDER = "#171109", "#21180E", "#5A4326"
GOLD, ORANGE, TEAL, TAN = "#E8A838", "#D2691E", "#2FB8AC", "#9C7B52"
CREAM, MUTED = "#F3E7D3", "#B9A88E"
GRID = "rgba(243,231,211,0.14)"
TIERS = ["Big", "Mid", "Small"]
TIER_COLOR = {"Big": GOLD, "Mid": TEAL, "Small": ORANGE}
YEARS = [2022, 2023, 2024, 2025]

# ---- layout heights (pixels). If you still see a page scroll, lower CH by 15-20 (and BIG by 30).
CH = 245        # height of each chart in the 2x2 grid
BIG = 560       # chart height on the Score weights tab
TBL_MAX = 480   # max table height (longer tables scroll inside the table only)

st.set_page_config(page_title="Egypt Opportunity Radar", page_icon=None, layout="wide", initial_sidebar_state="collapsed")

CSS = """
<style>
.stApp { background: radial-gradient(1100px 480px at 88% -8%, #4b2a0d 0%, rgba(23,17,9,0) 62%), __BG__; color: __CREAM__; }
[data-testid="stHeader"] { background: transparent; pointer-events: none; }
footer, [data-testid="stAppDeployButton"], [data-testid="stMainMenu"] { display: none; }
.block-container { padding: 0.5rem 1.6rem 0.2rem 1.6rem; max-width: 1850px; }
[data-testid="stVerticalBlock"] { gap: 0.5rem; }
html, body, .stMarkdown, p, label, li { color: __CREAM__; }

/* ---------- sidebar (slides in from the left) ---------- */
[data-testid="stSidebar"] { background: __PANEL__; border-right: 1px solid __BORDER__; }
[data-testid="stSidebar"] * { color: __CREAM__; }
[data-testid="stSidebarCollapseButton"] button, [data-testid="stSidebarCollapseButton"] svg { color: __CREAM__ !important; }
[data-testid="stSidebarCollapsedControl"], [data-testid="collapsedControl"], [data-testid="stExpandSidebarButton"] {
    display: flex !important; align-items: center; position: fixed; top: 20px; left: 36px; z-index: 1000;
    background: __GOLD__; border-radius: 999px; padding: 2px 18px 2px 6px; pointer-events: auto; cursor: pointer; }
[data-testid="stSidebarCollapsedControl"] *, [data-testid="collapsedControl"] *, [data-testid="stExpandSidebarButton"] * { color: #1b1208 !important; }
[data-testid="stSidebarCollapsedControl"]::after, [data-testid="collapsedControl"]::after, [data-testid="stExpandSidebarButton"]::after {
    content: "Filters"; color: #1b1208; font-weight: 700; font-size: 1rem; margin-left: 2px; }

/* ---------- header ---------- */
.hero { display: flex; align-items: center; gap: 16px; padding: 6px 24px 6px 190px; border: 1px solid __BORDER__; border-radius: 14px;
        background: linear-gradient(110deg, #2b1a0b 0%, #3c230e 55%, #7a4413 125%); min-height: 56px; }
.hero .t1 { color: __GOLD__; font-size: 1.5rem; font-weight: 700; letter-spacing: .4px; line-height: 1.1; }
.hero .t2 { color: __MUTED__; font-size: .88rem; margin-top: 2px; }
.hero .cnt { margin-left: auto; text-align: right; color: __MUTED__; font-size: .9rem; white-space: nowrap; line-height: 1.25; }
.hero .cnt b { color: __GOLD__; font-size: 1.25rem; }

/* ---------- kpi / cards ---------- */
.kpi { background: __PANEL__; border: 1px solid __BORDER__; border-radius: 12px; padding: 6px 10px; text-align: center; min-height: 80px; }
.kpi-v { font-size: 1.55rem; font-weight: 700; line-height: 1.15; }
.kpi-l { font-size: .9rem; font-weight: 600; margin-top: 1px; color: __CREAM__; }
.kpi-s { font-size: .78rem; color: __MUTED__; margin-top: 1px; }
.ptitle { color: __GOLD__; font-size: 1rem; font-weight: 700; margin: 0; }
.psub { color: __MUTED__; font-size: .8rem; margin: 0 0 2px 0; }
.note { color: __MUTED__; font-size: .82rem; }
div[class*="st-key-card_"] { border: 1px solid __BORDER__; border-radius: 14px; padding: 8px 14px 2px 14px; background: __PANEL__; }

/* ---------- tabs ---------- */
[data-baseweb="tab-list"], [role="tablist"] { gap: 6px; margin-top: 2px; }
button[data-baseweb="tab"], button[role="tab"] { font-size: .95rem; font-weight: 600; padding: 5px 16px; border-radius: 999px; background: #2a1f12;
        border: 1px solid __BORDER__; margin-right: 0; height: auto; }
button[data-baseweb="tab"] p, button[role="tab"] p { color: __CREAM__; font-size: .95rem; font-weight: 600; }
button[data-baseweb="tab"][aria-selected="true"], button[role="tab"][aria-selected="true"] { background: __GOLD__; }
button[data-baseweb="tab"][aria-selected="true"] p, button[role="tab"][aria-selected="true"] p { color: #1b1208 !important; }
[data-baseweb="tab-highlight"], [data-baseweb="tab-border"] { display: none; }

/* ---------- widgets ---------- */
[data-baseweb="select"] > div, [data-baseweb="input"] > div { background: #2a1f12 !important; border-color: __BORDER__ !important; color: __CREAM__ !important; }
[data-baseweb="tag"] { background: __GOLD__ !important; }
[data-baseweb="tag"] span { color: #1b1208 !important; }
[data-testid="stWidgetLabel"] p { color: __CREAM__ !important; font-size: .82rem; font-weight: 600; }
.stButton button, .stDownloadButton button { background: #2a1f12; color: __CREAM__; border: 1px solid __BORDER__; border-radius: 10px; font-weight: 600; }
.stButton button:hover, .stDownloadButton button:hover { border-color: __GOLD__; color: __GOLD__; }
</style>
"""
for _k, _v in {"__BG__": BG, "__PANEL__": PANEL, "__BORDER__": BORDER, "__GOLD__": GOLD, "__CREAM__": CREAM, "__MUTED__": MUTED}.items():
    CSS = CSS.replace(_k, _v)
st.markdown(CSS, unsafe_allow_html=True)

LOGO = f"""
<svg width="46" height="46" viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <circle cx="32" cy="32" r="29" fill="none" stroke="{TEAL}" stroke-width="2"/>
  <circle cx="32" cy="32" r="20" fill="none" stroke="{TEAL}" stroke-width="1.5" opacity=".7"/>
  <circle cx="32" cy="32" r="11" fill="none" stroke="{TEAL}" stroke-width="1.2" opacity=".5"/>
  <line x1="32" y1="32" x2="57" y2="17" stroke="{GOLD}" stroke-width="2"/>
  <polygon points="32,13 49,47 15,47" fill="{GOLD}"/>
  <polygon points="32,13 32,47 15,47" fill="{ORANGE}"/>
  <circle cx="51" cy="16" r="3.2" fill="{ORANGE}"/>
</svg>
"""

PALETTE = [GOLD, TEAL, ORANGE, "#7DC9BF", "#F0C36B", "#E3D2B0", "#C9A27E", "#5FD0C5", "#E08A4C", "#F3D9A4",
           "#B5832E", "#8FD9CF", "#D9A066", "#EDC989", "#4FA89F", "#C27A3A"]


# ------------------------------------------------------------------ helpers
def esc(html):
    """The dollar sign is escaped so Streamlit never reads it as LaTeX."""
    return html.replace("$", "&#36;")


def money(x, signed=False):
    if x is None or pd.isna(x):
        return "n/a"
    sign = "-" if x < 0 else ("+" if signed else "")
    a = abs(float(x))
    if a >= 1e9:
        s = f"${a / 1e9:,.1f}B"
    elif a >= 1e6:
        s = f"${a / 1e6:,.1f}M"
    elif a >= 1e3:
        s = f"${a / 1e3:,.1f}K"
    else:
        s = f"${a:,.0f}"
    return sign + s


def short(text, n=44):
    t = str(text).split(";")[0].strip()
    return t if len(t) <= n else t[: n - 1] + "…"


def pal(n):
    return [PALETTE[i % len(PALETTE)] for i in range(n)]


def to_bool(s):
    return s.map(lambda v: str(v).strip().lower() in ("true", "1", "1.0", "yes"))


def locate(name):
    here = Path(__file__).resolve().parent
    roots = [here, here.parent] + list(here.parents)[1:4]
    for root in roots:
        for sub in ("data/source_data", "data/scores data", "data/sql_ready", "data/raw", "data", ""):
            p = (root / sub / name) if sub else (root / name)
            if p.is_file():
                return p
    for root in roots[1:]:
        try:
            hit = next(root.rglob(name), None)
        except Exception:
            hit = None
        if hit is not None:
            return hit
    return None


def kpi(col, value, label, sub="", color=GOLD):
    col.markdown(esc(f'<div class="kpi"><div class="kpi-v" style="color:{color}">{value}</div>'
                     f'<div class="kpi-l">{label}</div><div class="kpi-s">{sub}</div></div>'), unsafe_allow_html=True)


_CARD = {"n": 0}


def card(col, title, sub=""):
    _CARD["n"] += 1
    box = col.container(key=f"card_{_CARD['n']}")
    box.markdown(esc(f'<div class="ptitle">{title}</div><div class="psub">{sub}</div>'), unsafe_allow_html=True)
    return box


def style(fig, h=CH, left=10, right=40, top=6, bottom=6, legend=False):
    fig.update_layout(height=h, margin=dict(l=left, r=right, t=top, b=bottom), paper_bgcolor="rgba(0,0,0,0)", plot_bgcolor="rgba(0,0,0,0)",
                      font=dict(color=CREAM, size=13), showlegend=legend, hoverlabel=dict(font_size=13),
                      legend=dict(orientation="h", y=1.1, x=0, font=dict(size=12, color=CREAM)))
    fig.update_xaxes(gridcolor=GRID, zeroline=False, tickfont=dict(size=12, color=CREAM), title_font=dict(color=CREAM), automargin=True)
    fig.update_yaxes(gridcolor=GRID, zeroline=False, tickfont=dict(size=12, color=CREAM), title_font=dict(color=CREAM), automargin=True)
    return fig


def draw(box, fig, key):
    box.plotly_chart(fig, width="stretch", theme=None, config={"displayModeBar": False}, key=key)


def hbar(labels, values, texts, colors, h=CH, xtitle="", log=False, key="", box=None, left=10, pad=1.5, fs=11):
    fig = go.Figure(go.Bar(y=labels, x=values, orientation="h", marker_color=colors, text=texts, textposition="outside",
                           textfont=dict(size=fs, color=CREAM), cliponaxis=False, hovertemplate="%{y}<br>%{text}<extra></extra>"))
    top = max([v for v in values if v is not None and not pd.isna(v)] + [1])
    if log:
        fig.update_xaxes(type="log", range=[np.log10(max(min([v for v in values if v > 0] + [top]) / 3, 1e-3)), np.log10(top * 12)])
    else:
        lo = min([v for v in values if v is not None and not pd.isna(v)] + [0])
        fig.update_xaxes(range=[lo * 1.35 if lo < 0 else 0, top * pad])
    if xtitle:
        fig.update_xaxes(title=xtitle)
    style(fig, h=h, left=left, right=20)
    fig.update_yaxes(tickfont=dict(size=fs))
    draw(box, fig, key)


def pie(box, labels, values, texts, key, h=CH, top=7):
    """Donut chart (values in USD). Keeps the biggest `top` slices and groups the rest as 'Other'. The legend on the right shows each name and its value."""
    df = pd.DataFrame({"l": [short(x, 30) for x in labels], "v": list(values), "t": list(texts)}).sort_values("v", ascending=False)
    if len(df) > top + 1:
        rest = df.iloc[top:]
        other = pd.DataFrame({"l": [f"Other ({len(rest)})"], "v": [rest["v"].sum()], "t": [f"{len(rest)} smaller sections combined"]})
        df = pd.concat([df.iloc[:top], other], ignore_index=True)
    names = [f"{l} · {money(v)}" for l, v in zip(df["l"], df["v"])]
    fig = go.Figure(go.Pie(labels=names, values=df["v"], customdata=df["t"], hole=0.45, sort=False, direction="clockwise",
                           domain=dict(x=[0.0, 0.46], y=[0, 1]),
                           marker=dict(colors=pal(len(names)), line=dict(color=BG, width=2)),
                           textinfo="percent", textposition="inside", insidetextorientation="horizontal",
                           textfont=dict(size=12, color="#1b1208"),
                           hovertemplate="%{customdata}<br>%{percent}<extra></extra>"))
    style(fig, h=h, left=4, right=4, top=4, bottom=4, legend=True)
    fig.update_layout(legend=dict(orientation="v", x=0.5, xanchor="left", y=0.5, yanchor="middle", font=dict(size=12)),
                      uniformtext=dict(minsize=10, mode="hide"))
    draw(box, fig, key)


def tree(box, labels, values, texts, colors, key, h=CH):
    fig = go.Figure(go.Treemap(labels=labels, parents=[""] * len(labels), values=values, text=texts, customdata=texts,
                               marker=dict(colors=colors, line=dict(color=BG, width=2)), textinfo="label+text",
                               textfont=dict(size=12, color="#1b1208"), tiling=dict(pad=3),
                               hovertemplate="%{label}<br>%{customdata}<extra></extra>"))
    style(fig, h=h, left=4, right=4, top=4, bottom=4)
    draw(box, fig, key)


def table(box, header, columns, key, h=None, widths=None, align=None):
    n = len(columns[0]) if columns else 0
    row_fill = [["#2a1f12" if i % 2 == 0 else "#33271a" for i in range(n)] for _ in columns]
    fig = go.Figure(go.Table(
        columnwidth=widths,
        header=dict(values=[f"<b>{x}</b>" for x in header], fill_color="#4a3318", font=dict(color=GOLD, size=13), align=align or "left", height=32,
                    line_color=BORDER),
        cells=dict(values=columns, fill_color=row_fill, font=dict(color=CREAM, size=13), align=align or "left", height=28, line_color=BORDER)))
    fig.update_layout(height=h or min(44 + 28 * max(n, 1), TBL_MAX), margin=dict(l=0, r=0, t=4, b=0), paper_bgcolor="rgba(0,0,0,0)")
    draw(box, fig, key)


def message(box, text):
    box.info(text)


# ------------------------------------------------------------------ data
@st.cache_data(show_spinner="Loading the project data...")
def load_all():
    paths = {n: locate(n) for n in ("Master_HS6.csv", "long_hs_sector.csv", "analysis_product_scores.csv")}
    missing = [n for n, p in paths.items() if p is None]
    if missing:
        return None, missing
    master = pd.read_csv(paths["Master_HS6.csv"], dtype={"hs6": str, "hs4": str, "hs2": str})
    sectors = pd.read_csv(paths["long_hs_sector.csv"], dtype={"hs6": str})
    scores = pd.read_csv(paths["analysis_product_scores.csv"], dtype={"hs6": str})
    master["hs6"] = master["hs6"].astype(str).str.strip()
    scores["hs6"] = scores["hs6"].astype(str).str.strip()
    sectors["hs6"] = sectors["hs6"].astype(str).str.strip()

    master["in_scope"] = master["analysis_scope"].eq("manufactured") & ~master["hs6"].isin(["880510", "999999"])
    d = master[master["in_scope"]].merge(scores, on="hs6", how="inner", suffixes=("", "_score")).reset_index(drop=True)

    for c in [f"imp_{y}_usd" for y in YEARS] + [f"exp_{y}_usd" for y in YEARS]:
        d[c] = pd.to_numeric(d[c], errors="coerce")
    d["supplier_concentrated"] = to_bool(d["supplier_concentrated"])
    d["in_guide"] = to_bool(d["in_imc_guide"])
    d["hs_section"] = d["hs_section"].fillna("Unknown")
    d["size_tier"] = pd.Categorical(d["size_tier"], categories=TIERS, ordered=True)

    sec_map = sectors.groupby("hs6")["sector"].apply(lambda s: sorted(set(s)))
    d["gov_sectors"] = d["hs6"].map(sec_map).apply(lambda v: v if isinstance(v, list) else [])
    d["in_sector"] = d["gov_sectors"].apply(len) > 0

    d["imp4"] = d[[f"imp_{y}_usd" for y in YEARS]].sum(axis=1)
    d["exp4"] = d[[f"exp_{y}_usd" for y in YEARS]].sum(axis=1)
    d["balance4"] = d["exp4"] - d["imp4"]
    d["label"] = d["hs6"] + " · " + d["description"].map(lambda x: short(x, 34))
    d["label_s"] = d["hs6"] + " · " + d["description"].map(lambda x: short(x, 30))
    d["local_flag"] = d["isic4_local_data_flag"].fillna("not linked")
    d["local_status"] = np.where(d["local_flag"].eq("ok"), "Reliable ISIC4", np.where(d["isic4_class"].notna(), "Suspect ISIC4", "Not linked"))
    d["supplier_known"] = d["supplier_concentrated"] & d["bn_hs6_main_supplier"].notna()
    d["growth_reliable"] = (d["imp_2022_usd"] >= 1e6) & (d["imp_2025_usd"] >= 10e6) & d["imp_cagr_22_25_pct"].notna()
    for c in ("supplier_share_imputed", "supplier_share_unavailable", "candidate", "import_score_priority", "export_score_priority"):
        d[c] = pd.to_numeric(d[c], errors="coerce").fillna(0).astype(int)
    d["supplier_text"] = np.where(d["bn_hs6_main_supplier"].notna(),
                                  d["bn_hs6_main_supplier"].astype(str) + np.where(d["bn_hs6_supplier_share_pct"].notna(), " (" + d["bn_hs6_supplier_share_pct"].round(0).astype("Int64").astype(str) + "%)", ""),
                                  np.where(d["supplier_share_imputed"].eq(1), "Imputed (class average)", np.where(d["supplier_share_unavailable"].eq(1), "No data", "Not flagged")))
    return (d, sectors), []


@st.cache_data(show_spinner=False)
def evidence_pillars(_d):
    """The five evidence-confidence pillars, rebuilt with the notebook formulas (weights 30/30/25/10/5)."""
    d = _d
    trade_fields = [f"imp_{y}_usd" for y in YEARS] + [f"exp_{y}_usd" for y in YEARS]
    trade_present = d[trade_fields].notna().sum(axis=1)
    out_p = d["isic4_local_output_usd"].notna()
    ratio_p = d["isic4_imports_to_local_output_ratio"].notna()
    sup_p = d["bn_hs6_supplier_share_pct"].notna()
    flag = d["local_flag"]
    mapped = d["isic4_class"].notna()
    local_p = out_p | ratio_p
    parts = pd.DataFrame(index=d.index)
    parts["t"] = trade_present / len(trade_fields) * 100
    parts["l"] = np.where(local_p, np.where(flag.eq("ok"), 90.0, 80.0), np.nan)
    parts["s"] = np.where(sup_p, 80.0, np.nan)
    p = pd.DataFrame(index=d.index)
    p["Source reliability (30%)"] = parts.mean(axis=1).fillna(0)
    p["ISIC4 mapping (30%)"] = np.where(mapped, 80.0, 50.0)
    p["Direct evidence (25%)"] = np.select([mapped & local_p, mapped, ~mapped], [80.0, 70.0, 60.0], default=60.0)
    cover = trade_present + 0.8 * out_p.astype(int) + 0.8 * ratio_p.astype(int) + sup_p.astype(int)
    p["Data coverage (10%)"] = cover / (len(trade_fields) + 1.6 + 1) * 100
    flags = pd.DataFrame({
        "a": ~flag.eq("ok"),
        "b": d["supplier_share_imputed"].eq(1) | d["supplier_share_unavailable"].eq(1),
        "c": d["imp_growth_method"].ne("cagr"),
        "d": d["exp_growth_method"].ne("cagr"),
        "e": False,
    })
    p["Non-imputation (5%)"] = (1 - flags.sum(axis=1) / flags.shape[1]) * 100
    return p


IMPORT_WEIGHTS = {"import_demand": 30, "local_manufacturing_output": 20, "local_production_share_proxy": 10,
                  "import_share_recorded_trade": 20, "import_growth": 10, "supplier_risk": 10}
WEIGHT_LABELS = {"import_demand": "Import demand", "local_manufacturing_output": "Local manufacturing output",
                 "local_production_share_proxy": "Local production share proxy", "import_share_recorded_trade": "Import share of recorded trade",
                 "import_growth": "Import growth", "supplier_risk": "Supplier risk"}
COMP_COLORS = [GOLD, TEAL, "#7DC9BF", ORANGE, "#C9A27E", "#9C7B52"]
PRESETS = {
    "Base (the notebook weights)": IMPORT_WEIGHTS,
    "Equal weights": {k: 1 for k in IMPORT_WEIGHTS},
    "Market size first": {"import_demand": 50, "local_manufacturing_output": 10, "local_production_share_proxy": 5, "import_share_recorded_trade": 20, "import_growth": 10, "supplier_risk": 5},
    "Local gap first": {"import_demand": 15, "local_manufacturing_output": 30, "local_production_share_proxy": 25, "import_share_recorded_trade": 15, "import_growth": 5, "supplier_risk": 10},
    "Supply risk first": {"import_demand": 20, "local_manufacturing_output": 10, "local_production_share_proxy": 10, "import_share_recorded_trade": 15, "import_growth": 5, "supplier_risk": 40},
    "Growth first": {"import_demand": 20, "local_manufacturing_output": 10, "local_production_share_proxy": 10, "import_share_recorded_trade": 15, "import_growth": 40, "supplier_risk": 5},
}


@st.cache_data(show_spinner=False)
def import_components(_d):
    """The six Import Substitution components (0 to 100), percentile inside each size class, as in the notebook."""
    d = _d

    def pct(series):
        out = pd.Series(50.0, index=d.index)
        for tier in TIERS:
            idx = d.index[d["size_tier"].astype(str).eq(tier)]
            v = series.loc[idx].dropna()
            if len(v) > 1 and v.nunique() > 1:
                out.loc[v.index] = (v.rank(method="min") - 1) / (len(v) - 1) * 100
        return out
    c = pd.DataFrame(index=d.index)
    c["import_demand"] = pct(d["avg_imports_4y_usd"])
    c["local_manufacturing_output"] = pct(d["isic4_local_output_usd"])
    ratio = pd.to_numeric(d["isic4_imports_to_local_output_ratio"], errors="coerce")
    proxy = pd.Series(np.where(ratio.notna() & ratio.ge(0), 100 / (1 + ratio), np.nan), index=d.index).round(8)
    c["local_production_share_proxy"] = pct(proxy)
    all_trade = d["imp4"] + d["exp4"]
    dep = pd.Series(np.where(all_trade.gt(0), d["imp4"] / all_trade * 100, np.nan), index=d.index).round(8)
    c["import_share_recorded_trade"] = pct(dep)
    g = pct(d["imp_growth_metric_pct"])
    c["import_growth"] = np.where(d["imp_growth_method"].eq("zero_base_proxy"), 50 + (g - 50) * 0.5, g)
    c["supplier_risk"] = pct(d["supplier_share_for_score"])
    return c


# ------------------------------------------------------------------ load
loaded, missing = load_all()
if loaded is None:
    st.error("Missing data files: " + ", ".join(missing) + ". Run the notebook first (it writes analysis_product_scores.csv into data/sql_ready) "
             "and keep Master_HS6.csv and long_hs_sector.csv in data/source_data.")
    st.stop()
    raise FileNotFoundError(", ".join(missing))
D, SECTORS = loaded
if D.empty:
    st.error("The scores file does not match Master_HS6.csv (no common HS6 codes).")
    st.stop()
    raise ValueError("no common products")

# ------------------------------------------------------------------ filters (sidebar, opened with the "Filters" button)
if "reset_n" not in st.session_state:
    st.session_state.reset_n = 0
rn = st.session_state.reset_n
gov_names = sorted({s for lst in D["gov_sectors"] for s in lst})
with st.sidebar:
    st.markdown('<div class="ptitle" style="font-size:1.4rem">Filters</div><div class="psub">Applied to every tab</div>', unsafe_allow_html=True)
    sel_size = st.multiselect("Size", TIERS, key=f"f_size_{rn}")
    sel_sec = st.multiselect("HS section", sorted(D["hs_section"].unique()), key=f"f_sec_{rn}")
    sel_gov = st.multiselect("Government sector", ["Outside government sectors"] + gov_names, key=f"f_gov_{rn}")
    if st.button("Reset filters", use_container_width=True):
        st.session_state.reset_n += 1
        st.rerun()

mask = pd.Series(True, index=D.index)
if sel_size:
    mask &= D["size_tier"].astype(str).isin(sel_size)
if sel_sec:
    mask &= D["hs_section"].isin(sel_sec)
if sel_gov:
    want = set(sel_gov) - {"Outside government sectors"}
    m = D["gov_sectors"].apply(lambda lst: any(s in want for s in lst))
    if "Outside government sectors" in sel_gov:
        m = m | ~D["in_sector"]
    mask &= m
F = D[mask]

st.markdown(f'<div class="hero">{LOGO}<div><div class="t1">Egypt Opportunity Radar</div>'
            f'<div class="t2">Which imported manufactured goods have the strongest case for local production, and where does Egypt already export?</div></div>'
            f'<div class="cnt"><b>{len(F):,}</b> of {len(D):,}<br>products in view</div></div>', unsafe_allow_html=True)

if F.empty:
    st.warning("No products match these filters. Open Filters and use Reset.")
    st.stop()
    raise ValueError("empty selection")

imp_y = [F[f"imp_{y}_usd"].sum() for y in YEARS]
exp_y = [F[f"exp_{y}_usd"].sum() for y in YEARS]
imp4, exp4 = F["imp4"].sum(), F["exp4"].sum()

tabs = st.tabs(["Trade Gap", "Supply Risk", "Opportunities", "Evidence", "Score weights"])

# ================================================================== 1. trade gap
with tabs[0]:
    cnt = F["size_tier"].astype(str).value_counts()
    k = st.columns(4)
    kpi(k[0], money(imp4), "Total imports (2022–25)", f"2025: {money(imp_y[-1])}", GOLD)
    kpi(k[1], money(exp4), "Total exports (2022–25)", f"2025: {money(exp_y[-1])}", TEAL)
    kpi(k[2], money(imp4 - exp4), "Trade gap (2022–25 deficit)", f"2025 balance: {money(exp_y[-1] - imp_y[-1])}", ORANGE)
    kpi(k[3], f"{len(F):,}", "Products by size class", f"Big {cnt.get('Big', 0):,} · Mid {cnt.get('Mid', 0):,} · Small {cnt.get('Small', 0):,}", CREAM)

    r1a, r1b = st.columns(2, gap="small")
    r2a, r2b = st.columns(2, gap="small")

    fig = go.Figure()
    for name, vals, color, fill in (("Imports", imp_y, GOLD, "rgba(232,168,56,0.30)"), ("Exports", exp_y, TEAL, "rgba(47,184,172,0.38)")):
        fig.add_trace(go.Scatter(x=YEARS, y=[v / 1e9 for v in vals], name=name, mode="lines+markers+text", line=dict(color=color, width=3),
                                 marker=dict(size=8), fill="tozeroy", fillcolor=fill, text=[f"${v / 1e9:.1f}B" for v in vals],
                                 textposition="top center", textfont=dict(size=12, color=color), cliponaxis=False))
    fig.update_xaxes(type="category", range=[-0.25, 3.25])
    fig.update_yaxes(title="USD billions", range=[0, max(imp_y) / 1e9 * 1.3])
    style(fig, h=CH, legend=True, right=20)
    fig.update_layout(legend=dict(orientation="h", y=1.12, x=0.7, font=dict(size=12)))
    draw(card(r1a, "Imports vs. Exports by Year", "Annual manufactured trade, USD billions"), fig, "p1_area")

    t = F.groupby("size_tier", observed=True).agg(v=("avg_imports_4y_usd", "sum"), n=("hs6", "count")).reindex(TIERS).dropna()
    t = t[t["n"] > 0]
    vals = (t["v"] / 1e6).clip(lower=0.01)
    fig = go.Figure(go.Bar(x=list(t.index.astype(str)), y=vals, marker_color=[TIER_COLOR[i] for i in t.index.astype(str)],
                           text=[f"{money(v * 1e6)} · {n:,} products" for v, n in zip(t["v"] / 1e6, t["n"])], textposition="outside",
                           textfont=dict(size=12, color=CREAM), cliponaxis=False))
    fig.update_yaxes(type="log", title="Avg imports, USD M (log)", range=[np.log10(max(vals.min() / 4, 0.001)), np.log10(vals.max() * 10)])
    style(fig, h=CH, right=20)
    draw(card(r1b, "Import Value by Size Class", "Average annual imports. Log scale keeps the small classes visible"), fig, "p1_tier")

    g = F.groupby("hs_section").agg(i=("imp4", "sum"), e=("exp4", "sum"))
    g["share"] = g["e"] / (g["i"] + g["e"]) * 100
    g["deficit"] = g["i"] - g["e"]
    gd = g[g["deficit"] > 0].sort_values("deficit", ascending=False)
    box = card(r2a, "Trade Deficit by HS Section", "Share of the total deficit, 2022–25. Sections with a surplus are left out")
    if gd.empty:
        message(box, "No HS section has a trade deficit in the current selection.")
    else:
        pie(box, gd.index.tolist(), gd["deficit"].tolist(),
            [f"{s}<br>Deficit {money(v)} · {100 - sh:.0f}% import-dependent" for s, v, sh in zip(gd.index, gd["deficit"], gd["share"])], key="p1_def")

    top = F.nlargest(15, "imp_2025_usd")
    tree(card(r2b, "Top 15 Imported Products", "Box size = 2025 imports. Hover for the size class"),
         top["label_s"].tolist(), (top["imp_2025_usd"] / 1e6).clip(lower=0.01).tolist(),
         [f"{money(v)} · {s}" for v, s in zip(top["imp_2025_usd"], top["size_tier"].astype(str))], pal(len(top)), key="p1_top")

# ================================================================== 2. supply risk
with tabs[1]:
    icagr = ((imp_y[-1] / imp_y[0]) ** (1 / 3) - 1) * 100 if imp_y[0] > 0 else np.nan
    ecagr = ((exp_y[-1] / exp_y[0]) ** (1 / 3) - 1) * 100 if exp_y[0] > 0 else np.nan
    conc_val = F.loc[F["supplier_concentrated"], "imp_2025_usd"].sum()
    conc_pct = conc_val / imp_y[-1] * 100 if imp_y[-1] > 0 else np.nan
    ind_all = F[F["local_flag"].eq("ok") & F["isic4_imports_to_local_output_ratio"].notna()].drop_duplicates("isic4_class")
    n_ind = len(ind_all)
    n_over = int((ind_all["isic4_imports_to_local_output_ratio"] > 1).sum())
    known = F["supplier_known"]
    kc = F[known].groupby("bn_hs6_main_supplier").agg(v=("imp_2025_usd", "sum"), n=("hs6", "count")).nlargest(10, "v").iloc[::-1]

    k = st.columns(4)
    kpi(k[0], f"{imp4 / (imp4 + exp4) * 100:.1f}%", "Import dependence", f"Export share: {exp4 / (imp4 + exp4) * 100:.1f}%", ORANGE)
    kpi(k[1], f"{icagr:+.1f}%" if pd.notna(icagr) else "n/a", "Import CAGR (2022–25)", f"Export CAGR: {ecagr:+.1f}%" if pd.notna(ecagr) else "", GOLD)
    kpi(k[2], f"{conc_pct:.0f}%" if pd.notna(conc_pct) else "n/a", "Concentrated supply", "Share of 2025 imports with a 50%+ single supplier", TEAL)
    kpi(k[3], f"{n_over} of {n_ind}", "Industries importing > local output", "Reliable ISIC4 data only", CREAM)

    r1a, r1b = st.columns(2, gap="small")
    r2a, r2b = st.columns(2, gap="small")

    box = card(r1a, "Top Supplier Countries", "Main supplier of concentrated imports, 2025 (USD billions · number of products)")
    if kc.empty:
        message(box, "No product with a confirmed supplier country in the current selection.")
    else:
        hbar(kc.index.tolist(), (kc["v"] / 1e9).tolist(), [f"{money(v)} · {n:,}" for v, n in zip(kc["v"], kc["n"])], GOLD, key="p2_country", box=box, pad=1.35)

    R = F[F["growth_reliable"]].nlargest(10, "imp_cagr_22_25_pct").iloc[::-1]
    box = card(r1b, "Fastest-Growing Imports", "Top 10 by import CAGR 2022–25 (≥ $1M in 2022 and ≥ $10M in 2025)")
    if R.empty:
        message(box, "No product has reliable growth in the current selection.")
    else:
        hbar(R["label_s"].tolist(), R["imp_cagr_22_25_pct"].tolist(), [f"{v:+.1f}%" for v in R["imp_cagr_22_25_pct"]], GOLD, key="p2_growth", box=box, pad=1.25)

    ind = ind_all.nlargest(10, "isic4_imports_to_local_output_ratio").iloc[::-1]
    box = card(r2a, "Industries Where Imports Exceed Local Output", "Top 10 ISIC4 industries by imports ÷ local output. Above 1× = imports exceed output")
    if ind.empty:
        message(box, "No industry with reliable local data in the current selection.")
    else:
        hbar([short(x, 40) for x in ind["isic4_name"]], ind["isic4_imports_to_local_output_ratio"].tolist(),
             [f"{v:.2f}×" for v in ind["isic4_imports_to_local_output_ratio"]], TEAL, key="p2_ind", box=box, pad=1.25)

    gv = F.explode("gov_sectors")
    gv = gv[gv["gov_sectors"].notna()]
    outside = F.loc[~F["in_sector"], "imp_2025_usd"].sum()
    box = card(r2b, "Imports by Government Sector", f"Top 12 sectors by 2025 imports. Outside every sector: {money(outside)}. Sectors can overlap")
    if gv.empty:
        message(box, "No government sector product in the current selection.")
    else:
        bs = gv.groupby("gov_sectors").agg(v=("imp_2025_usd", "sum"), n=("hs6", "nunique")).sort_values("v", ascending=False).head(12)
        tree(box, bs.index.tolist(), (bs["v"] / 1e6).clip(lower=0.01).tolist(), [f"{money(v)} · {n:,} products" for v, n in zip(bs["v"], bs["n"])],
             pal(len(bs)), key="p2_gov")

# ================================================================== 3. opportunities
with tabs[2]:
    pos4 = int((F["avg_exports_4y_usd"] > 0).sum())
    pos25 = int((F["exp_2025_usd"] > 0).sum())
    improving = int((F["exp_2025_usd"] > F["exp_2022_usd"]).sum())

    k = st.columns(4)
    kpi(k[0], f"{F['import_substitution_score'].mean():.1f}", "Avg import substitution score", f"Evidence confidence: {F['evidence_confidence_score'].mean():.1f} / 100", GOLD)
    kpi(k[1], f"{F['export_capability_score'].mean():.1f}", "Avg export capability score", "Egyptian domestic evidence only", TEAL)
    kpi(k[2], f"{pos4:,}", "Products with positive exports", f"{pos4 / len(F) * 100:.1f}% of scope (2025: {pos25:,})", CREAM)
    kpi(k[3], f"{improving:,}", "Improving export products", f"2025 above 2022 (CAGR above 0: {int((F['exp_cagr_22_25_pct'] > 0).sum()):,})", ORANGE)

    r1a, r1b = st.columns(2, gap="small")
    r2a, r2b = st.columns(2, gap="small")

    T = F.nlargest(10, "import_substitution_score").iloc[::-1]
    hbar(T["label_s"].tolist(), T["import_substitution_score"].tolist(), [f"{v:.1f}" for v in T["import_substitution_score"]], [TIER_COLOR[str(s)] for s in T["size_tier"]],
         key="p3_imp", pad=1.15,
         box=card(r1a, "Top Import Substitution Products", "Top 10 by the six-factor score (0–100). Big gold · Mid teal · Small orange"))

    N = F[F["balance4"] > 0].nlargest(10, "balance4").iloc[::-1]
    box = card(r1b, "Top Net Exporting Products", "Top 10 by positive 2022–25 trade balance")
    if N.empty:
        message(box, "No net-exporting product in the current selection.")
    else:
        hbar(N["label_s"].tolist(), (N["balance4"] / 1e6).tolist(), [money(v) for v in N["balance4"]], TEAL, key="p3_net", box=box, pad=1.25)

    s = F.groupby("hs_section").agg(v=("avg_exports_4y_usd", "sum"), sc=("export_capability_score", "mean")).nlargest(10, "v")
    box = card(r2a, "Exports by HS Section", "Average annual exports of the top 10 sections")
    if s["v"].sum() <= 0:
        message(box, "No exports in the current selection.")
    else:
        pie(box, s.index.tolist(), s["v"].tolist(), [f"{n}<br>{money(v)} · export score {sc:.1f}" for n, v, sc in zip(s.index, s["v"], s["sc"])], key="p3_sec")

    box = card(r2b, "Strategic Opportunity Matrix", "Each dot = one product. Gold = strong on both scores")
    fig = go.Figure()
    for name, color, size in (("not shortlisted", "rgba(243,231,211,0.30)", 5), ("export capability", TEAL, 7), ("import substitution", ORANGE, 7), ("both models", GOLD, 9)):
        m = F[F["shortlist_type"].eq(name)]
        if len(m):
            fig.add_trace(go.Scattergl(x=m["import_substitution_score"], y=m["export_capability_score"], mode="markers", name=name.capitalize(),
                                       marker=dict(color=color, size=size, line=dict(width=0)), text=m["label"],
                                       hovertemplate="%{text}<br>Import score %{x:.1f}<br>Export score %{y:.1f}<extra></extra>"))
    fig.update_xaxes(title="Import substitution score", range=[0, 102])
    fig.update_yaxes(title="Export capability score", range=[0, 102])
    style(fig, h=CH, legend=True, right=10)
    fig.update_layout(legend=dict(orientation="v", x=1.0, xanchor="right", y=0.0, yanchor="bottom", font=dict(size=11), bgcolor="rgba(23,17,9,0.7)"))
    draw(box, fig, "p3_matrix")

# ================================================================== 4. evidence
with tabs[3]:
    ev = F["evidence_confidence_score"]
    strong = int(F["local_flag"].eq("ok").sum())
    nonobs = int((F["supplier_share_imputed"].eq(1) | F["supplier_share_unavailable"].eq(1) | F["imp_growth_method"].ne("cagr") | F["exp_growth_method"].ne("cagr")).sum())

    k = st.columns(4)
    kpi(k[0], f"{ev.mean():.1f}", "Avg evidence confidence", "A supporting measure, not a ranking", GOLD)
    kpi(k[1], f"{strong:,}", "Strong evidence products", f"{strong / len(F) * 100:.1f}% have reliable ISIC4 local data", TEAL)
    kpi(k[2], f"{F.loc[F['local_flag'].eq('ok'), 'isic4_class'].nunique():,}", "Reliable ISIC4 industries", "Distinct industries with complete local data", CREAM)
    kpi(k[3], f"{nonobs:,}", "Products with non-observed inputs", f"{nonobs / len(F) * 100:.1f}% use an imputed or proxy input", ORANGE)

    r1a, r1b = st.columns(2, gap="small")

    et = np.select([ev >= 85, ev >= 75], ["High (85+)", "Medium (75–85)"], default="Low (below 75)")
    ct = pd.crosstab(F["size_tier"].astype(str), et).reindex(TIERS).fillna(0)
    fig = go.Figure()
    for name, color in (("High (85+)", TEAL), ("Medium (75–85)", GOLD), ("Low (below 75)", ORANGE)):
        v = ct[name].astype(float) if name in ct.columns else pd.Series([0.0] * 3, index=TIERS)
        fig.add_trace(go.Bar(x=TIERS, y=v, name=name, marker_color=color, text=[f"{x:,.0f}" if x > 0 else "" for x in v], textposition="inside",
                             textfont=dict(size=12, color="#1b1208")))
    fig.update_layout(barmode="stack", uniformtext=dict(minsize=10, mode="hide"))
    fig.update_yaxes(title="Products")
    style(fig, h=CH, legend=True, right=10)
    fig.update_layout(legend=dict(orientation="h", y=1.12, x=0.3, font=dict(size=12)))
    draw(card(r1a, "Evidence Confidence by Size Class", "Product counts, split by confidence level"), fig, "p4_dist")

    P = evidence_pillars(D).loc[F.index].mean().sort_values()
    hbar(P.index.tolist(), P.tolist(), [f"{v:.1f}" for v in P], [GOLD if v >= 80 else ORANGE for v in P], key="p4_pillars",
         box=card(r1b, "Evidence Confidence Components", "Average score (0–100) of the five weighted pillars"), pad=1.15)

    # read the controls' last values first, so the card subtitle can show the product count
    prof = st.session_state.get("e_prof", "All shortlisted")
    cut = st.session_state.get("e_cut", 0)
    if prof == "Import substitution":
        S = F[F["import_score_priority"].eq(1)]
    elif prof == "Export capability":
        S = F[F["export_score_priority"].eq(1)]
    elif prof == "Both models":
        S = F[F["import_score_priority"].eq(1) & F["export_score_priority"].eq(1)]
    else:
        S = F[F["candidate"].eq(1)]
    S = S[S["evidence_confidence_score"] >= cut]
    if prof == "Import substitution":
        S = S.sort_values("import_substitution_score", ascending=False)
    elif prof == "Export capability":
        S = S.sort_values("export_capability_score", ascending=False)
    else:
        S = S.assign(_k=S[["import_substitution_score", "export_capability_score"]].max(axis=1)).sort_values("_k", ascending=False)

    box = card(st, "Priority Shortlist", f"Top-quartile products of their size class. {len(S):,} products match. Scroll inside the table for more rows")
    lay = box.columns([1, 3.6], gap="small")
    lay[0].selectbox("Model", ["All shortlisted", "Import substitution", "Export capability", "Both models"], key="e_prof")
    lay[0].slider("Min. evidence confidence", 0, 100, 0, 5, key="e_cut")
    rr = lay[0].columns(2, vertical_alignment="bottom")
    nrows = rr[0].selectbox("Rows", [10, 15, 25, 50], index=1, key="e_rows")
    rr[1].download_button("CSV", S[["hs6", "description", "size_tier", "import_substitution_score", "export_capability_score", "evidence_confidence_score"]].to_csv(index=False).encode("utf-8"),
                          "prioritized_shortlist.csv", "text/csv", key="e_dl", use_container_width=True)
    if S.empty:
        message(lay[1], "No product in this shortlist for the current selection.")
    else:
        V = S.head(nrows)
        table(lay[1], ["HS6", "Product", "Size", "Profile", "Supplier risk", "Avg imports", "Trade balance", "Import", "Export", "Evidence"],
              [V["hs6"].tolist(), [short(x, 44) for x in V["description"]], V["size_tier"].astype(str).tolist(), V["shortlist_type"].tolist(), V["supplier_text"].tolist(),
               [money(x) for x in V["avg_imports_4y_usd"]], [money(x, True) for x in V["avg_exports_4y_usd"] - V["avg_imports_4y_usd"]],
               [f"{x:.1f}" for x in V["import_substitution_score"]], [f"{x:.1f}" for x in V["export_capability_score"]], [f"{x:.1f}" for x in V["evidence_confidence_score"]]],
              key="p4_table", h=CH + 10, widths=[65, 280, 55, 130, 150, 90, 100, 65, 65, 75])

# ================================================================== 5. score weights
with tabs[4]:
    comp = import_components(D)
    cols = list(IMPORT_WEIGHTS)
    base_w = pd.Series(IMPORT_WEIGHTS, dtype=float)
    base_score = (comp[cols] * base_w).sum(axis=1) / base_w.sum()
    left, mid, right = st.columns([1.15, 1.35, 1.35], gap="small")

    box = card(left, "Weights", "Only the proportions matter. Pick a scenario, then adjust the sliders")
    scenario = box.selectbox("Scenario", list(PRESETS), key="w_scn")
    sc = box.columns(2)
    wv = {}
    for i, (key_, label) in enumerate(WEIGHT_LABELS.items()):
        wv[key_] = sc[i % 2].slider(label, 0, 60, int(PRESETS[scenario][key_]), 5, key=f"w_{key_}_{scenario}")
    oc = box.columns([1, 1])
    cls = oc[0].selectbox("Rank inside", ["All classes", "Big", "Mid", "Small"], key="w_cls")
    topn = oc[1].select_slider("Products shown", [10, 15, 20, 30], value=15, key="w_top")
    tot_w = sum(wv.values())

    if tot_w == 0:
        box.error("At least one weight must be above zero.")
    else:
        new_w = pd.Series(wv, dtype=float)
        W = D[["hs6", "label", "size_tier", "description"]].copy()
        W["new_score"] = (comp[cols] * new_w).sum(axis=1) / tot_w
        W["base_score"] = base_score
        sel = W.loc[W.index.intersection(F.index)]
        if cls != "All classes":
            sel = sel[sel["size_tier"].astype(str).eq(cls)]
        sel = sel.assign(new_rank=sel["new_score"].rank(ascending=False, method="first").astype(int),
                         base_rank=sel["base_score"].rank(ascending=False, method="first").astype(int)).sort_values("new_rank")
        sel["move"] = sel["base_rank"] - sel["new_rank"]
        top = sel.head(topn)
        diff = (base_score - D["import_substitution_score"]).abs().max()

        contrib = pd.DataFrame({k_: new_w[k_] * comp.loc[top.index, k_] / tot_w for k_ in cols})
        fig = go.Figure()
        ylab = [f"{r}. {short(l, 26)}" for r, l in zip(top["new_rank"], top["label"].str.split(" · ").str[1])][::-1]
        for i, k_ in enumerate(cols):
            fig.add_trace(go.Bar(y=ylab, x=contrib[k_].iloc[::-1], orientation="h", name=WEIGHT_LABELS[k_], marker_color=COMP_COLORS[i]))
        fig.update_layout(barmode="stack")
        fig.update_xaxes(title="Score points contributed by each factor", range=[0, 100])
        style(fig, h=BIG - 30, legend=True, left=10, right=10)
        fig.update_layout(legend=dict(orientation="h", y=1.1, x=0, font=dict(size=10)))
        draw(card(mid, "Score Breakdown by Factor", f"Top {len(top)} products ({cls.lower()}) under the new weights"), fig, "p5_stack")

        tb = card(right, "Ranking Under the New Weights", f"Change = places gained (+) or lost (−) vs. the notebook weights. Base-score check: max diff {diff:.3f}")
        table(tb, ["Rank", "Change", "HS6", "Product", "Size", "New", "Base"],
              [top["new_rank"].astype(str).tolist(), [f"{m:+d}" if m else "0" for m in top["move"]], top["hs6"].tolist(), [short(x, 34) for x in top["description"]],
               top["size_tier"].astype(str).tolist(), [f"{x:.1f}" for x in top["new_score"]], [f"{x:.1f}" for x in top["base_score"]]],
              key="p5_table", h=min(44 + 28 * len(top), BIG - 30), widths=[45, 60, 65, 230, 50, 55, 55])