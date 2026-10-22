package com.fightcodex.fightcodex.modules.conquista.repository;

import com.fightcodex.fightcodex.modules.conquista.entity.ConquistaEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public interface IConquistaRepository extends JpaRepository<ConquistaEntity, UUID> {

}
