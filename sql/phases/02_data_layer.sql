-- ============================================================================
-- PHASE 2: DATA LAYER — STRUCTURED + UNSTRUCTURED TABLES
-- ============================================================================

-- 2.1 Product catalog (structured)
CREATE OR REPLACE TABLE AI_AGENT_DB.CURATED.PRODUCTS (
    PRODUCT_ID   NUMBER AUTOINCREMENT,
    PRODUCT_NAME VARCHAR(200),
    CATEGORY     VARCHAR(100),
    PRICE        NUMBER(10,2),
    REGION       VARCHAR(50),
    LAUNCH_DATE  DATE,
    STATUS       VARCHAR(20) DEFAULT 'ACTIVE',
    CREATED_AT   TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 2.2 Sales transactions (structured)
CREATE OR REPLACE TABLE AI_AGENT_DB.CURATED.SALES (
    SALE_ID          NUMBER AUTOINCREMENT,
    PRODUCT_ID       NUMBER,
    CUSTOMER_SEGMENT VARCHAR(50),
    REGION           VARCHAR(50),
    SALE_DATE        DATE,
    QUANTITY         NUMBER,
    REVENUE          NUMBER(12,2),
    CREATED_AT       TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 2.3 Knowledge base (unstructured — feeds the RAG pipeline)
CREATE OR REPLACE TABLE AI_AGENT_DB.CURATED.KNOWLEDGE_BASE (
    DOC_ID       NUMBER AUTOINCREMENT,
    TITLE        VARCHAR(500),
    CONTENT      VARCHAR(16777216),
    CATEGORY     VARCHAR(100),
    SOURCE       VARCHAR(200),
    AUTHOR       VARCHAR(100),   -- PII — masking policy applied in Phase 6
    CREATED_DATE DATE,
    LAST_UPDATED TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 2.4 Seed product catalog
INSERT INTO AI_AGENT_DB.CURATED.PRODUCTS
    (PRODUCT_NAME, CATEGORY, PRICE, REGION, LAUNCH_DATE)
VALUES
    ('DataVault Pro',  'Storage',          299.99, 'North America', '2024-01-15'),
    ('QueryEngine X',  'Analytics',        499.99, 'EMEA',          '2024-03-01'),
    ('StreamFlow',     'Data Engineering', 199.99, 'APAC',          '2024-06-10'),
    ('SecureConnect',  'Security',         399.99, 'North America', '2024-02-20'),
    ('AI Insights',    'AI/ML',            699.99, 'Global',        '2024-09-01');

-- 2.5 Generate 500 random sales rows
INSERT INTO AI_AGENT_DB.CURATED.SALES
    (PRODUCT_ID, CUSTOMER_SEGMENT, REGION, SALE_DATE, QUANTITY, REVENUE)
SELECT
    UNIFORM(1, 5, RANDOM()),
    CASE UNIFORM(1,3,RANDOM())
        WHEN 1 THEN 'Enterprise'
        WHEN 2 THEN 'Mid-Market'
        ELSE 'SMB'
    END,
    CASE UNIFORM(1,4,RANDOM())
        WHEN 1 THEN 'North America'
        WHEN 2 THEN 'EMEA'
        WHEN 3 THEN 'APAC'
        ELSE 'LATAM'
    END,
    DATEADD(DAY, -UNIFORM(1,365,RANDOM()), CURRENT_DATE()),
    UNIFORM(1, 50, RANDOM()),
    UNIFORM(1000, 50000, RANDOM())
FROM TABLE(GENERATOR(ROWCOUNT => 500));

-- 2.6 Seed knowledge base documents
INSERT INTO AI_AGENT_DB.CURATED.KNOWLEDGE_BASE
    (TITLE, CONTENT, CATEGORY, SOURCE, AUTHOR, CREATED_DATE)
VALUES
    (
        'Agent Identity Best Practices',
        'AI agents in production must have verifiable identities. Key principles: '
        '1) Identity at creation - define rights before execution. '
        '2) Scoped access with expiration. '
        '3) Governance on outputs, not just inputs. '
        '4) Lifecycle tracking that outlasts the agent. '
        '5) Human oversight as periodic audit.',
        'Governance', 'Internal Policy', 'Security Team', '2025-01-15'
    ),
    (
        'Data Access Policy for AI Agents',
        'All AI agents must operate under dedicated service roles with least-privilege access. '
        'Agents must not inherit user permissions directly. '
        'Access must be time-bounded and auditable. '
        'Derived insights from combined data sources require additional authorization.',
        'Security', 'Compliance', 'CISO Office', '2025-02-01'
    ),
    (
        'Product Overview - DataVault Pro',
        'DataVault Pro is our enterprise storage solution supporting petabyte-scale workloads. '
        'Features include automatic encryption, cross-region replication, and zero-copy cloning. '
        'Ideal for regulated industries requiring SOC2 compliance.',
        'Product', 'Product Team', 'PM Team', '2024-12-01'
    );
