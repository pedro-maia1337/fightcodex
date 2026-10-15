CREATE TABLE inventario (
    id_player    UUID        NOT NULL,
    id_item      UUID        NOT NULL,
    data_compra  TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_inventario PRIMARY KEY (id_player, id_item),
    CONSTRAINT fk_inventario_player FOREIGN KEY (id_player) REFERENCES player (id) ON DELETE CASCADE,
    CONSTRAINT fk_inventario_item   FOREIGN KEY (id_item)   REFERENCES item (id)   ON DELETE CASCADE
);

CREATE INDEX idx_inventario_item ON inventario (id_item);
