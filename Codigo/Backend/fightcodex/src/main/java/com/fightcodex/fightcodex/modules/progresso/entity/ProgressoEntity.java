package com.fightcodex.fightcodex.modules.progresso.entity;

import com.fightcodex.fightcodex.modules.fase.entity.FaseEntity;
import jakarta.persistence.*;
import lombok.*;

import java.time.OffsetDateTime;

@Table(name = "progresso")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class ProgressoEntity {

    @EmbeddedId
    private ProgressoId id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "id_fase", insertable = false, updatable = false)
    private FaseEntity fase;

    @Column(columnDefinition = "TIMESTAMPTZ", nullable = false)
    private OffsetDateTime data;

    @Column(name = "quantidade_mortes", nullable = false)
    private Integer quantidadeMortes;

}
