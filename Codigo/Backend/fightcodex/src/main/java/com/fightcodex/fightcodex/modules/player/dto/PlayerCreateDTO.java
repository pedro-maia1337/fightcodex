package com.fightcodex.fightcodex.modules.player.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.*;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString(exclude = "senha")
public class PlayerCreateDTO {

    @NotBlank(message = "é obrigatório")
    @Size(max = 100, message = "deve ter no máximo 100 caracteres")
    private String nome;

    @NotBlank(message = "é obrigatório")
    @Email(message = "e-mail inválido")
    @Size(max = 255, message = "deve ter no máximo 255 caracteres")
    private String email;

    @NotBlank(message = "é obrigatório")
    @Size(min = 8, max = 72, message = "deve ter entre 8 e 72 caracteres")
    private String senha;
}
