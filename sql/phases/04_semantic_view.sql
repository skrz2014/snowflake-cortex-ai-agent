-- ============================================================================
-- PHASE 4: SEMANTIC VIEW (Cortex Analyst — Text-to-SQL)
-- ============================================================================
-- NOTE: SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML may not be GA in all trial regions.
-- If this call fails, go to:
--   Snowsight → AI & ML → Cortex Analyst → Semantic Models
-- and build the model visually or upload the YAML directly.
-- ============================================================================

CALL SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML(
    'AI_AGENT_DB.AGENT',
    $$
name: sales_analytics
description: "Sales analytics semantic view for AI agent"

tables:
  - name: products
    description: "Product catalog"
    base_table:
      database: AI_AGENT_DB
      schema: CURATED
      table: PRODUCTS
    primary_key:
      columns:
        - PRODUCT_ID
    dimensions:
      - name: product_name
        synonyms: ["product", "item"]
        description: "Name of the product"
        expr: PRODUCT_NAME
        data_type: VARCHAR
      - name: category
        synonyms: ["product category", "type"]
        description: "Product category"
        expr: CATEGORY
        data_type: VARCHAR
        is_enum: true
      - name: region
        synonyms: ["market", "geography"]
        description: "Product region"
        expr: REGION
        data_type: VARCHAR
        is_enum: true
    time_dimensions:
      - name: launch_date
        description: "Product launch date"
        expr: LAUNCH_DATE
        data_type: DATE
    facts:
      - name: price
        description: "Product price"
        expr: PRICE
        data_type: NUMBER

  - name: sales
    description: "Sales transactions"
    base_table:
      database: AI_AGENT_DB
      schema: CURATED
      table: SALES
    dimensions:
      - name: customer_segment
        synonyms: ["segment", "customer type"]
        description: "Customer market segment"
        expr: CUSTOMER_SEGMENT
        data_type: VARCHAR
        is_enum: true
      - name: sale_region
        synonyms: ["sales region", "territory"]
        description: "Region where sale occurred"
        expr: REGION
        data_type: VARCHAR
        is_enum: true
    time_dimensions:
      - name: sale_date
        synonyms: ["order date", "transaction date"]
        description: "Date of sale"
        expr: SALE_DATE
        data_type: DATE
    facts:
      - name: quantity
        description: "Units sold"
        expr: QUANTITY
        data_type: NUMBER
      - name: revenue
        description: "Revenue from sale"
        expr: REVENUE
        data_type: NUMBER
    metrics:
      - name: total_revenue
        synonyms: ["total sales", "revenue"]
        description: "Sum of all revenue"
        expr: SUM(REVENUE)
      - name: total_units_sold
        synonyms: ["units", "quantity sold"]
        description: "Total units sold"
        expr: SUM(QUANTITY)
      - name: avg_order_value
        synonyms: ["AOV", "average sale"]
        description: "Average revenue per transaction"
        expr: AVG(REVENUE)
      - name: transaction_count
        synonyms: ["number of sales", "order count"]
        description: "Total number of transactions"
        expr: COUNT(*)

relationships:
  - name: sales_to_products
    left_table: sales
    right_table: products
    relationship_columns:
      - left_column: PRODUCT_ID
        right_column: PRODUCT_ID

verified_queries:
  - name: revenue_by_region
    question: "What is the total revenue by region?"
    sql: |
      SELECT REGION, SUM(REVENUE) AS TOTAL_REVENUE
      FROM AI_AGENT_DB.CURATED.SALES
      GROUP BY REGION
      ORDER BY TOTAL_REVENUE DESC
    use_as_onboarding_question: true

  - name: top_products
    question: "What are the top selling products?"
    sql: |
      SELECT p.PRODUCT_NAME,
             SUM(s.REVENUE)  AS TOTAL_REVENUE,
             SUM(s.QUANTITY) AS TOTAL_UNITS
      FROM AI_AGENT_DB.CURATED.SALES s
      JOIN AI_AGENT_DB.CURATED.PRODUCTS p ON s.PRODUCT_ID = p.PRODUCT_ID
      GROUP BY p.PRODUCT_NAME
      ORDER BY TOTAL_REVENUE DESC
    use_as_onboarding_question: true
    $$
);
