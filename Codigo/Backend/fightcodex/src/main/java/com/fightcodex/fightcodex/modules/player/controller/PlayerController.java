package com.fightcodex.fightcodex.modules.player.controller;

import com.fightcodex.fightcodex.modules.player.dto.PlayerCreateDTO;
import com.fightcodex.fightcodex.modules.player.dto.PlayerResponseDTO;
import com.fightcodex.fightcodex.modules.player.dto.PlayerUpdateDTO;
import com.fightcodex.fightcodex.modules.player.service.PlayerService;
import com.fightcodex.fightcodex.security.PlayerAutenticado;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@Tag(name = "Player")
@RestController
@RequestMapping("/v1/player")
@RequiredArgsConstructor
public class PlayerController {

    private final PlayerService playerService;

    @Operation(summary = "Dados do player autenticado")
    @SecurityRequirement(name = "bearerAuth")
    @GetMapping("/me")
    @ResponseStatus(HttpStatus.OK)
    public PlayerResponseDTO findMe(@AuthenticationPrincipal PlayerAutenticado player) {
        return playerService.find(player.getId());
    }

    @Operation(summary = "Cadastra um player (sem autenticação)")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public PlayerResponseDTO create(@Valid @RequestBody PlayerCreateDTO player) {
        return playerService.create(player);
    }

    @Operation(summary = "Edita o próprio player (apenas o id do token)")
    @SecurityRequirement(name = "bearerAuth")
    @PutMapping("/{id}")
    @ResponseStatus(HttpStatus.OK)
    @PreAuthorize("#id == principal.id")
    public PlayerResponseDTO update(@Valid @RequestBody PlayerUpdateDTO player, @PathVariable UUID id) {
        return playerService.update(player, id);
    }

    @Operation(summary = "Exclui o próprio player (apenas o id do token)")
    @SecurityRequirement(name = "bearerAuth")
    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("#id == principal.id")
    public void delete(@PathVariable UUID id) {
        playerService.delete(id);
    }

}
