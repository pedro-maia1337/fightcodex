package com.fightcodex.fightcodex.modules.playerconquista.repository;

import com.fightcodex.fightcodex.modules.playerconquista.entity.PlayerConquistaEntity;
import com.fightcodex.fightcodex.modules.playerconquista.entity.PlayerConquistaId;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface IPlayerConquistaRepository extends JpaRepository<PlayerConquistaEntity, PlayerConquistaId> {

    @EntityGraph(attributePaths = "conquista")
    Page<PlayerConquistaEntity> findAllByIdIdPlayer(UUID idPlayer, Pageable pageable);

    @EntityGraph(attributePaths = "conquista")
    Optional<PlayerConquistaEntity> findWithConquistaById(PlayerConquistaId id);

}
