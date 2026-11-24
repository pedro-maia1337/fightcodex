package com.fightcodex.fightcodex.modules.saveslot.repository;

import com.fightcodex.fightcodex.modules.saveslot.entity.SaveSlotEntity;
import com.fightcodex.fightcodex.modules.saveslot.entity.SaveSlotId;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface ISaveSlotRepository extends JpaRepository<SaveSlotEntity, SaveSlotId> {

    List<SaveSlotEntity> findAllByIdIdPlayerOrderByIdSlotAsc(UUID idPlayer);

}
