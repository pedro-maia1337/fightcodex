-- Mantém apenas 1 conquista por período (desbloqueada após passar na prova),
-- migrando eventuais registros já desbloqueados e removendo duplicatas.
INSERT OR IGNORE INTO player_conquista (id_conquista, data)
SELECT 'bbb67014-0e21-4c85-aa1f-1e97c2ca0164', data
FROM player_conquista
WHERE id_conquista = 'c1000001-7d3b-4e91-8a52-6c0f9e2b4d01';

INSERT OR IGNORE INTO player_conquista (id_conquista, data)
SELECT 'f1a957f8-5fcb-4cc0-86b4-4e0b893a6cb9', data
FROM player_conquista
WHERE id_conquista = 'c1000002-7d3b-4e91-8a52-6c0f9e2b4d02';

INSERT OR IGNORE INTO player_conquista (id_conquista, data)
SELECT '79e72daa-af8b-4a95-b558-2e3d29a1f3fe', data
FROM player_conquista
WHERE id_conquista = 'c1000003-7d3b-4e91-8a52-6c0f9e2b4d03';

DELETE FROM sync_pendente
WHERE tipo = 'conquista'
  AND chave IN (
    'c1000001-7d3b-4e91-8a52-6c0f9e2b4d01',
    'c1000002-7d3b-4e91-8a52-6c0f9e2b4d02',
    'c1000003-7d3b-4e91-8a52-6c0f9e2b4d03'
  );

DELETE FROM conquista
WHERE id IN (
  'c1000001-7d3b-4e91-8a52-6c0f9e2b4d01',
  'c1000002-7d3b-4e91-8a52-6c0f9e2b4d02',
  'c1000003-7d3b-4e91-8a52-6c0f9e2b4d03'
);
