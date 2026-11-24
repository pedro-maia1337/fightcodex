INSERT INTO conquista (id, nome, descricao, logo) VALUES
    (
        'c1000001-7d3b-4e91-8a52-6c0f9e2b4d01',
        '1º Período Concluído',
        'Venceu o desafio de Fundamentos do Prof. Felipe Belém e avançou para o 2º período.',
        'assets/achievements/conquista_periodo_1.png'
    ),
    (
        'c1000002-7d3b-4e91-8a52-6c0f9e2b4d02',
        '2º Período Concluído',
        'Venceu o desafio de Listas Encadeadas do Prof. Ilo e avançou para o 3º período.',
        'assets/achievements/conquista_periodo_2.png'
    ),
    (
        'c1000003-7d3b-4e91-8a52-6c0f9e2b4d03',
        '3º Período Concluído',
        'Venceu o desafio de Árvores Binárias do Prof. Max e avançou para o 4º período.',
        'assets/achievements/conquista_periodo_3.png'
    ),
    (
        'c1000004-7d3b-4e91-8a52-6c0f9e2b4d04',
        '4º Período Concluído',
        'Venceu o desafio de Grafos do Prof. Silvio e concluiu todos os períodos!',
        'assets/achievements/conquista_periodo_4.png'
    ),
    (
        'c2000001-7d3b-4e91-8a52-6c0f9e2b4d01',
        'Primeiro Favor no Campus',
        'Concluiu sua primeira mini-missão ajudando um colega da PUC Minas.',
        'assets/achievements/conquista_missao_1.png'
    ),
    (
        'c2000002-7d3b-4e91-8a52-6c0f9e2b4d02',
        'Entregador Oficial',
        'Concluiu 5 mini-missões pelos prédios do campus.',
        'assets/achievements/conquista_missao_5.png'
    ),
    (
        'c2000003-7d3b-4e91-8a52-6c0f9e2b4d03',
        'Lenda da Turma',
        'Concluiu 10 mini-missões e conquistou a amizade de toda a faculdade!',
        'assets/achievements/conquista_missao_10.png'
    )
ON CONFLICT (id) DO NOTHING;
