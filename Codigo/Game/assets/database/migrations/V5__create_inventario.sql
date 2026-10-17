CREATE TABLE inventario (
    id_item      TEXT NOT NULL,
    data_compra  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    CONSTRAINT pk_inventario PRIMARY KEY (id_item),
    CONSTRAINT fk_inventario_item FOREIGN KEY (id_item) REFERENCES item (id) ON DELETE CASCADE
);
