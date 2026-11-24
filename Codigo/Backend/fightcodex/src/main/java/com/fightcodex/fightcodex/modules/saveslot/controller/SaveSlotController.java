package com.fightcodex.fightcodex.modules.saveslot.controller;

import com.fightcodex.fightcodex.modules.saveslot.dto.SaveSlotResponseDTO;
import com.fightcodex.fightcodex.modules.saveslot.dto.SaveSlotUpsertDTO;
import com.fightcodex.fightcodex.modules.saveslot.service.SaveSlotService;
import com.fightcodex.fightcodex.security.PlayerAutenticado;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@Tag(name = "Save Slot")
@SecurityRequirement(name = "bearerAuth")
@RestController
@RequestMapping("/v1/save-slot")
@RequiredArgsConstructor
public class SaveSlotController {

    private final SaveSlotService saveSlotService;

    @Operation(summary = "Lista os slots de save salvos pelo player autenticado (1 a 3)")
    @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public List<SaveSlotResponseDTO> listAll(@AuthenticationPrincipal PlayerAutenticado player) {
        return saveSlotService.listAll(player.getId());
    }

    @Operation(summary = "Busca um slot de save específico (1 a 3) do player autenticado")
    @GetMapping("/{slot}")
    @ResponseStatus(HttpStatus.OK)
    public SaveSlotResponseDTO find(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable int slot) {
        return saveSlotService.find(player.getId(), slot);
    }

    @Operation(summary = "Cria ou atualiza um slot de save (1 a 3) do player autenticado")
    @PutMapping("/{slot}")
    @ResponseStatus(HttpStatus.OK)
    public SaveSlotResponseDTO upsert(@AuthenticationPrincipal PlayerAutenticado player,
                                      @PathVariable int slot,
                                      @Valid @RequestBody SaveSlotUpsertDTO dto) {
        return saveSlotService.upsert(player.getId(), slot, dto);
    }

    @Operation(summary = "Apaga um slot de save (1 a 3) do player autenticado")
    @DeleteMapping("/{slot}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable int slot) {
        saveSlotService.delete(player.getId(), slot);
    }

}
