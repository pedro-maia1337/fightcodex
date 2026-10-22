package com.fightcodex.fightcodex.modules.resposta.repository;

import com.fightcodex.fightcodex.modules.resposta.entity.RespostaEntity;
import com.fightcodex.fightcodex.modules.resposta.entity.RespostaId;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface IRespostaRepository extends JpaRepository<RespostaEntity, RespostaId> {

    @EntityGraph(attributePaths = "alternativa")
    Page<RespostaEntity> findAllByIdIdPlayer(UUID idPlayer, Pageable pageable);

    @EntityGraph(attributePaths = "alternativa")
    Page<RespostaEntity> findAllByIdIdPlayerAndPerguntaIdQuiz(UUID idPlayer, UUID idQuiz, Pageable pageable);

    @EntityGraph(attributePaths = "alternativa")
    Optional<RespostaEntity> findWithAlternativaById(RespostaId id);

}
