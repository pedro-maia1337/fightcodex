-- Mantém apenas 1 conquista por período no Backend, migrando conquistas já obtidas.
INSERT INTO player_conquista (id_player, id_conquista, data)
SELECT id_player, 'bbb67014-0e21-4c85-aa1f-1e97c2ca0164'::uuid, data
FROM player_conquista
WHERE id_conquista = 'c1000001-7d3b-4e91-8a52-6c0f9e2b4d01'::uuid
ON CONFLICT (id_player, id_conquista) DO NOTHING;

INSERT INTO player_conquista (id_player, id_conquista, data)
SELECT id_player, 'f1a957f8-5fcb-4cc0-86b4-4e0b893a6cb9'::uuid, data
FROM player_conquista
WHERE id_conquista = 'c1000002-7d3b-4e91-8a52-6c0f9e2b4d02'::uuid
ON CONFLICT (id_player, id_conquista) DO NOTHING;

INSERT INTO player_conquista (id_player, id_conquista, data)
SELECT id_player, '79e72daa-af8b-4a95-b558-2e3d29a1f3fe'::uuid, data
FROM player_conquista
WHERE id_conquista = 'c1000003-7d3b-4e91-8a52-6c0f9e2b4d03'::uuid
ON CONFLICT (id_player, id_conquista) DO NOTHING;

DELETE FROM conquista
WHERE id IN (
    'c1000001-7d3b-4e91-8a52-6c0f9e2b4d01'::uuid,
    'c1000002-7d3b-4e91-8a52-6c0f9e2b4d02'::uuid,
    'c1000003-7d3b-4e91-8a52-6c0f9e2b4d03'::uuid
);
