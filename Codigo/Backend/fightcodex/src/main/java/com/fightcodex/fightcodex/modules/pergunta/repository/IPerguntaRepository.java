package com.fightcodex.fightcodex.modules.pergunta.repository;

import com.fightcodex.fightcodex.modules.pergunta.entity.PerguntaEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public interface IPerguntaRepository extends JpaRepository<PerguntaEntity, UUID> {

}
