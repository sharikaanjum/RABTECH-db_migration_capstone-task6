BEGIN;

CREATE TABLE customer (
    customer_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name    text NOT NULL,
    email        text NOT NULL UNIQUE,
    city         text NOT NULL,
    created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE product (
    product_id    integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_name  text NOT NULL,
    unit_price    numeric(10,2) NOT NULL CHECK (unit_price > 0),
    stock         integer NOT NULL DEFAULT 0 CHECK (stock >= 0)
);

CREATE TABLE orders (
    order_id     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id  integer NOT NULL REFERENCES customer (customer_id),
    order_date   date NOT NULL DEFAULT CURRENT_DATE,
    status       text NOT NULL DEFAULT 'placed',
    CONSTRAINT chk_orders_status
        CHECK (status IN ('placed', 'shipped', 'delivered', 'cancelled'))
);

CREATE TABLE order_item (
    order_id    integer NOT NULL REFERENCES orders (order_id) ON DELETE CASCADE,
    product_id  integer NOT NULL REFERENCES product (product_id),
    quantity    integer NOT NULL CHECK (quantity > 0),
    unit_price  numeric(10,2) NOT NULL CHECK (unit_price > 0),
    PRIMARY KEY (order_id, product_id)
);

INSERT INTO schema_migrations (version, description)
VALUES ('001', 'create core tables');

COMMIT;
