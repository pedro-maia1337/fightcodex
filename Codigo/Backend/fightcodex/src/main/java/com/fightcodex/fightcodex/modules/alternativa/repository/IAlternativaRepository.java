package com.fightcodex.fightcodex.modules.alternativa.repository;

import com.fightcodex.fightcodex.modules.alternativa.entity.AlternativaEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public interface IAlternativaRepository extends JpaRepository<AlternativaEntity, UUID> {

}
