package com.fightcodex.fightcodex.modules.playerconquista.entity;

import com.fightcodex.fightcodex.modules.conquista.entity.ConquistaEntity;
import jakarta.persistence.*;
import lombok.*;

import java.time.OffsetDateTime;

@Table(name = "player_conquista")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class PlayerConquistaEntity {

    @EmbeddedId
    private PlayerConquistaId id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "id_conquista", insertable = false, updatable = false)
    private ConquistaEntity conquista;

    @Column(columnDefinition = "TIMESTAMPTZ", nullable = false)
    private OffsetDateTime data;

}
