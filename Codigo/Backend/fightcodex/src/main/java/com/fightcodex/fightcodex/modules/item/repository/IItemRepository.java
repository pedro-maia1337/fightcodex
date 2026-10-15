package com.fightcodex.fightcodex.modules.item.repository;

import com.fightcodex.fightcodex.modules.item.entity.ItemEntity;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public interface IItemRepository extends JpaRepository<ItemEntity, UUID> {

    @Query("""
            SELECT i FROM ItemEntity i
            WHERE (:nome IS NULL OR LOWER(i.nome) LIKE :nome)
            AND (:tipo IS NULL OR i.tipo = :tipo)
            """)
    Page<ItemEntity> findAllByFilter(@Param("nome") String nome,
                                     @Param("tipo") String tipo,
                                     Pageable pageable);

}
