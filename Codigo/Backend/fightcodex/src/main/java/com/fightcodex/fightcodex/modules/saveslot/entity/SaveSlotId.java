package com.fightcodex.fightcodex.modules.saveslot.entity;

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
public class SaveSlotId implements Serializable {

    @Column(name = "id_player", nullable = false)
    private UUID idPlayer;

    @Column(name = "slot", nullable = false)
    private Short slot;

}
