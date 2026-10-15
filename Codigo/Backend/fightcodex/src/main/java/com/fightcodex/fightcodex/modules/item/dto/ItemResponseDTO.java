package com.fightcodex.fightcodex.modules.item.dto;

import lombok.*;

import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class ItemResponseDTO {
    private UUID id;

    private String nome;

    private String tipo;

    private Integer valor;
}
