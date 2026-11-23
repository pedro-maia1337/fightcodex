INSERT INTO conquista (id, nome, descricao, logo)
VALUES (
    'bbb67014-0e21-4c85-aa1f-1e97c2ca0164',
    'Fluxo Encerrado',
    'Derrote a Sentinela do Fluxo e conclua a fase de Lógica de Programação.',
    'assets/achievements/conquista_lg.png'
)
ON CONFLICT (id) DO NOTHING;
