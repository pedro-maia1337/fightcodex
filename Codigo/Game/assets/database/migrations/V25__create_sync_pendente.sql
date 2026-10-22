CREATE TABLE sync_pendente (
    tipo    TEXT    NOT NULL,
    chave   TEXT    NOT NULL,
    versao  INTEGER NOT NULL DEFAULT 1,
    CONSTRAINT pk_sync_pendente PRIMARY KEY (tipo, chave)
);
