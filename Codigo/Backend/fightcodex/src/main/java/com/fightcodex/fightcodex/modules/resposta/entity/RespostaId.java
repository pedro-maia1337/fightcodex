package com.fightcodex.fightcodex.modules.resposta.entity;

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
public class RespostaId implements Serializable {

    @Column(name = "id_pergunta", nullable = false)
    private UUID idPergunta;

    @Column(name = "id_player", nullable = false)
    private UUID idPlayer;

}
