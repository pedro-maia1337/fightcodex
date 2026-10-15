package com.fightcodex.fightcodex.modules.player.repository;

import com.fightcodex.fightcodex.modules.player.entity.PlayerEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface IPlayerRepository extends JpaRepository<PlayerEntity, UUID> {

    Optional<PlayerEntity> findByEmail(String email);

    boolean existsByEmail(String email);

    boolean existsByEmailAndIdNot(String email, UUID id);

}
