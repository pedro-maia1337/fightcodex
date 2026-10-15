CREATE TABLE item (
    id     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nome   VARCHAR(100) NOT NULL,
    tipo   VARCHAR(50)  NOT NULL,
    valor  INTEGER      NOT NULL DEFAULT 0,
    CONSTRAINT ck_item_valor CHECK (valor >= 0)
);

CREATE INDEX idx_item_tipo ON item (tipo);
