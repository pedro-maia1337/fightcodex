-- Adiciona os colegas Matheus Magalhães e Yasmin Torres ao campus da PUC.
INSERT INTO npc (id, nome, x, y) VALUES ('b2000024-7d3b-4e91-8a52-6c0f9e2b4d24', 'Matheus Magalhães', 24, -4) ON CONFLICT (id) DO NOTHING;
INSERT INTO npc (id, nome, x, y) VALUES ('b2000025-7d3b-4e91-8a52-6c0f9e2b4d25', 'Yasmin Torres', 26, -6) ON CONFLICT (id) DO NOTHING;
