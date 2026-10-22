package com.fightcodex.fightcodex.modules.inventario.repository;

import com.fightcodex.fightcodex.modules.inventario.entity.InventarioEntity;
import com.fightcodex.fightcodex.modules.inventario.entity.InventarioId;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface IInventarioRepository extends JpaRepository<InventarioEntity, InventarioId> {

    @EntityGraph(attributePaths = "item")
    Page<InventarioEntity> findAllByIdIdPlayer(UUID idPlayer, Pageable pageable);

    @EntityGraph(attributePaths = "item")
    Optional<InventarioEntity> findWithItemById(InventarioId id);

}
