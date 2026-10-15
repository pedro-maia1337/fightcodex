package com.fightcodex.fightcodex.modules.item.dto;

import lombok.*;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class ItemFilterDTO {
    private String nome;

    private String tipo;
}
