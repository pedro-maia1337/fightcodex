package com.fightcodex.fightcodex.modules.fase.controller;

import com.fightcodex.fightcodex.modules.fase.dto.FaseProgressaoDTO;
import com.fightcodex.fightcodex.modules.fase.service.FaseService;
import com.fightcodex.fightcodex.security.PlayerAutenticado;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@Tag(name = "Fase")
@SecurityRequirement(name = "bearerAuth")
@RestController
@RequestMapping("/v1/fase")
@RequiredArgsConstructor
public class FaseController {

    private final FaseService faseService;

    @Operation(summary = "Lista as fases na ordem da campanha, com o que o player autenticado já concluiu e desbloqueou")
    @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public List<FaseProgressaoDTO> progressao(@AuthenticationPrincipal PlayerAutenticado player) {
        return faseService.progressao(player.getId());
    }

}
