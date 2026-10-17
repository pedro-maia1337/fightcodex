CREATE TABLE player_conquista (
    id_conquista  TEXT NOT NULL,
    data          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    CONSTRAINT pk_player_conquista PRIMARY KEY (id_conquista),
    CONSTRAINT fk_pconquista_conquista FOREIGN KEY (id_conquista) REFERENCES conquista (id) ON DELETE CASCADE
);
