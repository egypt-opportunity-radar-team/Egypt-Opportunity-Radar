# Egypt Opportunity Radar
## Project Documentation

### 1. Project Overview

Egypt Opportunity Radar is a data analytics project that aims to identify potential manufacturing opportunities in Egypt by analyzing import dependency, export performance, and local production evidence.

The project focuses on identifying products that may offer opportunities for import substitution or export development.

### 2. Project Objectives

- Analyze Egypt's import and export patterns.
- Identify products with high import demand.
- Evaluate local manufacturing evidence.
- Identify potential manufacturing opportunities.
- Prioritize products using analytical scoring models.

### 3. Data Collection

The project uses multiple data sources:

- **UN Comtrade:** Import and export data from 2022 to 2025.
- **UNIDO:** Industrial production data.
- **Trade Bottlenecks:** Supplier-related information.
- **Government Localization Sectors:** 28 sectors.
- **IMC:** 81 investment opportunities.

### 4. Data Cleaning & Integration

The collected datasets were prepared using Python through:

- Handling missing values and duplicates.
- Standardizing product and industry codes.
- Checking data quality and inconsistencies.
- Connecting HS6 trade products with ISIC4 industrial activities.

The resulting master dataset contains 5,268 HS6 products.

### 5. Data Analysis

Exploratory and statistical analysis covered:

- Import and export trends.
- Import dependency and export-to-import ratios.
- Product growth patterns.
- Supplier concentration.
- Local production evidence.

Products were classified into Big, Mid, and Small categories using the Jenks Natural Breaks method.

### 6. Scoring System & Opportunity Selection

Three scoring models were developed:

- **Import Substitution Score:** Evaluates potential opportunities to reduce import dependency.
- **Export Capability Score:** Evaluates export development potential.
- **Evidence Confidence Score:** Measures the reliability of available evidence.

Products were shortlisted based on their scores within each category, combining import substitution and export capability opportunities.

### 7. Tools & Technologies

Python, Pandas, NumPy, SQL, Matplotlib, Seaborn, Power BI, Tableau, Streamlit, and Plotly.

### 8. Team Members & Responsibilities

**Mahmoud Ashraf**
- SQL analysis and data validation.
- Python and statistical analysis.
- Developing the three scoring models.
- Product classification and opportunity selection.

**Yousef Nagah**
- Dynamic dashboard development.
- Dashboard schema design.
- Developing and presenting Questions 5–10.

**Nourhan Hany**
- Power BI report development.
- Interactive charts, KPIs, and data visualization.

**Abdullah Alshazly**
- Tableau dashboard development.
- Data visualization and analytical storytelling.

**Ruqaya Shaded**
- Data gathering from project sources.
- Python data cleaning and preparation.
- Descriptive analysis and initial data exploration.

### 9. Project Workflow

The project followed these main stages:

1. Data gathering and collection.
2. Data cleaning and preparation.
3. Data integration and classification.
4. Exploratory and statistical analysis.
5. SQL analysis and validation.
6. Scoring system development.
7. Opportunity selection.
8. Dashboard development using Streamlit, Power BI, and Tableau.

### 10. Final Outcomes

The project delivers an analytical framework for understanding Egypt's import dependency, evaluating local production evidence, and identifying potential manufacturing and export opportunities through interactive dashboards.

### 11. Limitations

Some production data is older than the trade data, and some products have limited or missing local production evidence. Missing evidence does not necessarily mean that local manufacturing does not exist.

The identified opportunities require further investigation before being considered confirmed investment projects.

### 12. Conclusion

Egypt Opportunity Radar combines data analytics, statistical methods, scoring systems, and interactive visualization to support the identification and prioritization of potential manufacturing opportunities in Egypt.
