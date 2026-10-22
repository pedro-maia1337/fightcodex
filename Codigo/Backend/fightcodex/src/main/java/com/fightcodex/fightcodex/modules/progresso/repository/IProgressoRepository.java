package com.fightcodex.fightcodex.modules.progresso.repository;

import com.fightcodex.fightcodex.modules.progresso.entity.ProgressoEntity;
import com.fightcodex.fightcodex.modules.progresso.entity.ProgressoId;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface IProgressoRepository extends JpaRepository<ProgressoEntity, ProgressoId> {

    @EntityGraph(attributePaths = "fase")
    Page<ProgressoEntity> findAllByIdIdPlayer(UUID idPlayer, Pageable pageable);

    @EntityGraph(attributePaths = "fase")
    Optional<ProgressoEntity> findWithFaseById(ProgressoId id);

}
