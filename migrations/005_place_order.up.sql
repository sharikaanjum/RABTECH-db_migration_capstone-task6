BEGIN;

CREATE OR REPLACE PROCEDURE place_order(
    p_customer_id integer,
    p_product_id  integer,
    p_quantity    integer,
    INOUT p_order_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_price numeric(10,2);
    v_stock integer;
BEGIN
    IF p_quantity IS NULL OR p_quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be positive, got %', p_quantity;
    END IF;

    -- Lock the product row so two buyers cannot take the same stock
    SELECT unit_price, stock INTO v_price, v_stock
    FROM product WHERE product_id = p_product_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product % does not exist', p_product_id;
    END IF;

    IF v_stock < p_quantity THEN
        RAISE EXCEPTION 'Insufficient stock: % available, % requested', v_stock, p_quantity;
    END IF;

    INSERT INTO orders (customer_id) VALUES (p_customer_id)
    RETURNING order_id INTO p_order_id;

    INSERT INTO order_item (order_id, product_id, quantity, unit_price)
    VALUES (p_order_id, p_product_id, p_quantity, v_price);

    UPDATE product SET stock = stock - p_quantity WHERE product_id = p_product_id;
END;
$$;

INSERT INTO schema_migrations (version, description)
VALUES ('005', 'place_order stored procedure');

COMMIT;
