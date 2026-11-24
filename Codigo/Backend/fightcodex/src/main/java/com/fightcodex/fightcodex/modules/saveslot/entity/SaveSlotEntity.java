package com.fightcodex.fightcodex.modules.saveslot.entity;

import jakarta.persistence.Column;
import jakarta.persistence.EmbeddedId;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import lombok.*;

import java.time.OffsetDateTime;

@Table(name = "save_slot")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class SaveSlotEntity {

    @EmbeddedId
    private SaveSlotId id;

    @Column(name = "personagem_id", length = 50, nullable = false)
    private String personagemId;

    @Column(name = "saldo", nullable = false)
    private Integer saldo;

    @Column(name = "fases_vencidas", nullable = false)
    private Integer fasesVencidas;

    @Column(name = "dia_label", length = 40, nullable = false)
    private String diaLabel;

    @Column(name = "concluido", nullable = false)
    private Boolean concluido;

    @Column(name = "estado_json", columnDefinition = "TEXT", nullable = false)
    private String estadoJson;

    @Column(name = "atualizado_em", columnDefinition = "TIMESTAMPTZ", nullable = false)
    private OffsetDateTime atualizadoEm;

}
