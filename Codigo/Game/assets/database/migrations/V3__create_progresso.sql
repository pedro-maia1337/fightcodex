CREATE TABLE progresso (
    id_fase            TEXT    NOT NULL,
    data               TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    quantidade_mortes  INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT pk_progresso PRIMARY KEY (id_fase),
    CONSTRAINT fk_progresso_fase   FOREIGN KEY (id_fase) REFERENCES fase (id) ON DELETE CASCADE,
    CONSTRAINT ck_progresso_mortes CHECK (quantidade_mortes >= 0)
);
