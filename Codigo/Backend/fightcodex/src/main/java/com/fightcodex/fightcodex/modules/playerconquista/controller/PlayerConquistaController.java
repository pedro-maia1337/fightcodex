package com.fightcodex.fightcodex.modules.playerconquista.controller;

import com.fightcodex.fightcodex.modules.playerconquista.dto.PlayerConquistaCreateDTO;
import com.fightcodex.fightcodex.modules.playerconquista.dto.PlayerConquistaResponseDTO;
import com.fightcodex.fightcodex.modules.playerconquista.service.PlayerConquistaService;
import com.fightcodex.fightcodex.security.PlayerAutenticado;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@Tag(name = "Player Conquista")
@SecurityRequirement(name = "bearerAuth")
@RestController
@RequestMapping("/v1/player-conquista")
@RequiredArgsConstructor
public class PlayerConquistaController {

    private final PlayerConquistaService playerConquistaService;

    @Operation(summary = "Lista as conquistas desbloqueadas pelo player autenticado")
    @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public Page<PlayerConquistaResponseDTO> listAll(@AuthenticationPrincipal PlayerAutenticado player,
                                                    @PageableDefault(sort = "data", direction = Sort.Direction.DESC) Pageable pageable) {
        return playerConquistaService.listAll(player.getId(), pageable);
    }

    @Operation(summary = "Busca uma conquista desbloqueada pelo player autenticado")
    @GetMapping("/{idConquista}")
    @ResponseStatus(HttpStatus.OK)
    public PlayerConquistaResponseDTO find(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable UUID idConquista) {
        return playerConquistaService.find(player.getId(), idConquista);
    }

    @Operation(summary = "Desbloqueia uma conquista para o player autenticado")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public PlayerConquistaResponseDTO create(@AuthenticationPrincipal PlayerAutenticado player,
                                             @Valid @RequestBody PlayerConquistaCreateDTO playerConquista) {
        return playerConquistaService.create(player.getId(), playerConquista);
    }

    @Operation(summary = "Remove uma conquista desbloqueada pelo player autenticado")
    @DeleteMapping("/{idConquista}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable UUID idConquista) {
        playerConquistaService.delete(player.getId(), idConquista);
    }

}
