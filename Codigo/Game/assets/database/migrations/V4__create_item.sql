CREATE TABLE item (
    id     TEXT PRIMARY KEY NOT NULL DEFAULT (lower(hex(randomblob(4))) || '-' || lower(hex(randomblob(2))) || '-4' || substr(lower(hex(randomblob(2))), 2) || '-' || substr('89ab', 1 + (abs(random()) % 4), 1) || substr(lower(hex(randomblob(2))), 2) || '-' || lower(hex(randomblob(6)))),
    nome   TEXT    NOT NULL,
    tipo   TEXT    NOT NULL,
    valor  INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT ck_item_valor CHECK (valor >= 0)
);

CREATE INDEX idx_item_tipo ON item (tipo);
