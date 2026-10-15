package com.fightcodex.fightcodex.modules.auth.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.*;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString(exclude = "senha")
public class LoginRequestDTO {

    @NotBlank(message = "é obrigatório")
    private String email;

    @NotBlank(message = "é obrigatório")
    private String senha;

}
