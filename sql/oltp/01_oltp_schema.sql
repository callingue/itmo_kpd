CREATE TABLE categories (
    category_id   SERIAL PRIMARY KEY,
    name          VARCHAR(150) NOT NULL,
    parent_id     INT REFERENCES categories(category_id),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE products (
    product_id    SERIAL PRIMARY KEY,
    sku           VARCHAR(50) NOT NULL UNIQUE,
    name          VARCHAR(255) NOT NULL,
    category_id   INT NOT NULL REFERENCES categories(category_id),
    unit          VARCHAR(20) NOT NULL DEFAULT 'pcs',
    base_price    NUMERIC(12, 2),
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE suppliers (
    supplier_id   SERIAL PRIMARY KEY,
    name          VARCHAR(255) NOT NULL,
    tax_id        VARCHAR(30) UNIQUE,
    country       VARCHAR(100),
    email         VARCHAR(150),
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE warehouses (
    warehouse_id  SERIAL PRIMARY KEY,
    code          VARCHAR(30) NOT NULL UNIQUE,
    name          VARCHAR(150) NOT NULL,
    city          VARCHAR(100) NOT NULL,
    address       VARCHAR(255),
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE storage_zones (
    zone_id       SERIAL PRIMARY KEY,
    warehouse_id  INT NOT NULL REFERENCES warehouses(warehouse_id),
    zone_code     VARCHAR(30) NOT NULL,
    zone_type     VARCHAR(50) NOT NULL,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (warehouse_id, zone_code)
);

CREATE TABLE movement_types (
    movement_type_id SMALLSERIAL PRIMARY KEY,
    code             VARCHAR(30) NOT NULL UNIQUE,
    description      VARCHAR(150) NOT NULL,
    direction_sign   SMALLINT NOT NULL
);

INSERT INTO movement_types (code, description, direction_sign) VALUES
    ('RECEIPT',    'Поступление от поставщика',  1),
    ('SHIPMENT',   'Отгрузка со склада',        -1),
    ('TRANSFER',   'Межскладское перемещение',   0),
    ('ADJUSTMENT', 'Инвентаризация / списание',  0)
ON CONFLICT (code) DO UPDATE
SET description = EXCLUDED.description,
    direction_sign = EXCLUDED.direction_sign;

CREATE TABLE receipts (
    receipt_id    BIGSERIAL PRIMARY KEY,
    doc_number    VARCHAR(50) NOT NULL UNIQUE,
    supplier_id   INT NOT NULL REFERENCES suppliers(supplier_id),
    warehouse_id  INT NOT NULL REFERENCES warehouses(warehouse_id),
    receipt_date  TIMESTAMPTZ NOT NULL,
    status        VARCHAR(30) NOT NULL DEFAULT 'COMPLETED',
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE receipt_items (
    receipt_item_id BIGSERIAL PRIMARY KEY,
    receipt_id      BIGINT NOT NULL REFERENCES receipts(receipt_id) ON DELETE CASCADE,
    product_id      INT NOT NULL REFERENCES products(product_id),
    quantity        NUMERIC(14, 3),
    unit_price      NUMERIC(12, 2),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE shipments (
    shipment_id   BIGSERIAL PRIMARY KEY,
    doc_number    VARCHAR(50) NOT NULL UNIQUE,
    warehouse_id  INT NOT NULL REFERENCES warehouses(warehouse_id),
    customer_name VARCHAR(255),
    shipment_date TIMESTAMPTZ NOT NULL,
    status        VARCHAR(30) NOT NULL DEFAULT 'COMPLETED',
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE shipment_items (
    shipment_item_id BIGSERIAL PRIMARY KEY,
    shipment_id      BIGINT NOT NULL REFERENCES shipments(shipment_id) ON DELETE CASCADE,
    product_id       INT NOT NULL REFERENCES products(product_id),
    quantity         NUMERIC(14, 3),
    unit_price       NUMERIC(12, 2),
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE stock_movements (
    movement_id         BIGSERIAL PRIMARY KEY,
    product_id          INT NOT NULL REFERENCES products(product_id),
    movement_type_id    SMALLINT NOT NULL REFERENCES movement_types(movement_type_id),
    quantity            NUMERIC(14, 3),
    unit_price          NUMERIC(12, 2),
    movement_at         TIMESTAMPTZ NOT NULL,
    source_zone_id      INT REFERENCES storage_zones(zone_id),
    target_zone_id      INT REFERENCES storage_zones(zone_id),
    document_type       VARCHAR(30) NOT NULL,
    document_id         BIGINT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    modified_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE stock_balances (
    balance_id    BIGSERIAL PRIMARY KEY,
    zone_id       INT NOT NULL REFERENCES storage_zones(zone_id),
    product_id    INT NOT NULL REFERENCES products(product_id),
    quantity      NUMERIC(14, 3) NOT NULL DEFAULT 0,
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (zone_id, product_id)
);

CREATE INDEX idx_products_modified      ON products(modified_at);
CREATE INDEX idx_suppliers_modified     ON suppliers(modified_at);
CREATE INDEX idx_warehouses_modified    ON warehouses(modified_at);
CREATE INDEX idx_receipts_modified      ON receipts(modified_at);
CREATE INDEX idx_shipments_modified     ON shipments(modified_at);
CREATE INDEX idx_movements_modified     ON stock_movements(modified_at);
CREATE INDEX idx_movements_at           ON stock_movements(movement_at);
CREATE INDEX idx_movements_product      ON stock_movements(product_id);
CREATE INDEX idx_balances_zone_product  ON stock_balances(zone_id, product_id);

CREATE OR REPLACE FUNCTION trg_set_modified_at()
RETURNS TRIGGER AS $$ BEGIN NEW.modified_at = NOW(); RETURN NEW; END; $$ LANGUAGE plpgsql;

CREATE TRIGGER trg_categories_mod      BEFORE UPDATE ON categories      FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_products_mod        BEFORE UPDATE ON products        FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_suppliers_mod       BEFORE UPDATE ON suppliers       FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_warehouses_mod      BEFORE UPDATE ON warehouses      FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_storage_zones_mod   BEFORE UPDATE ON storage_zones   FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_receipts_mod        BEFORE UPDATE ON receipts        FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_receipt_items_mod   BEFORE UPDATE ON receipt_items   FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_shipments_mod       BEFORE UPDATE ON shipments       FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_shipment_items_mod  BEFORE UPDATE ON shipment_items  FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
CREATE TRIGGER trg_stock_movements_mod BEFORE UPDATE ON stock_movements FOR EACH ROW EXECUTE FUNCTION trg_set_modified_at();
