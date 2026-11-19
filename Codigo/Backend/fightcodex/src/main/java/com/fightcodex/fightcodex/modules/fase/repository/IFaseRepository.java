package com.fightcodex.fightcodex.modules.fase.repository;

import com.fightcodex.fightcodex.modules.fase.entity.FaseEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface IFaseRepository extends JpaRepository<FaseEntity, UUID> {

    Optional<FaseEntity> findByOrdem(Integer ordem);

    List<FaseEntity> findAllByOrdemNotNullOrderByOrdemAsc();

}
