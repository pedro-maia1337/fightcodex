package com.fightcodex.fightcodex.modules.progresso.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import lombok.*;

import java.io.Serializable;
import java.util.UUID;

@Embeddable
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
@EqualsAndHashCode
public class ProgressoId implements Serializable {

    @Column(name = "id_player", nullable = false)
    private UUID idPlayer;

    @Column(name = "id_fase", nullable = false)
    private UUID idFase;

}
