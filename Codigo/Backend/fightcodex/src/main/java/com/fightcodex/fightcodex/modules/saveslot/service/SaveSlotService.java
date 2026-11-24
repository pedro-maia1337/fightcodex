package com.fightcodex.fightcodex.modules.saveslot.service;

import com.fightcodex.fightcodex.common.exception.NaoEncontradoException;
import com.fightcodex.fightcodex.common.exception.RegraNegocioException;
import com.fightcodex.fightcodex.modules.conquista.entity.ConquistaEntity;
import com.fightcodex.fightcodex.modules.conquista.repository.IConquistaRepository;
import com.fightcodex.fightcodex.modules.player.repository.IPlayerRepository;
import com.fightcodex.fightcodex.modules.playerconquista.entity.PlayerConquistaEntity;
import com.fightcodex.fightcodex.modules.playerconquista.entity.PlayerConquistaId;
import com.fightcodex.fightcodex.modules.playerconquista.repository.IPlayerConquistaRepository;
import com.fightcodex.fightcodex.modules.saveslot.dto.SaveSlotResponseDTO;
import com.fightcodex.fightcodex.modules.saveslot.dto.SaveSlotUpsertDTO;
import com.fightcodex.fightcodex.modules.saveslot.entity.SaveSlotEntity;
import com.fightcodex.fightcodex.modules.saveslot.entity.SaveSlotId;
import com.fightcodex.fightcodex.modules.saveslot.repository.ISaveSlotRepository;
import jakarta.transaction.Transactional;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SaveSlotService {

    private static final String SLOT_INVALIDO = "O slot deve ser 1, 2 ou 3.";
    private static final String SLOT_NAO_ENCONTRADO = "Save não encontrado neste slot.";
    private static final String PLAYER_NAO_ENCONTRADO = "Player não encontrado";

    private final ISaveSlotRepository saveSlotRepository;
    private final IPlayerRepository playerRepository;
    private final IConquistaRepository conquistaRepository;
    private final IPlayerConquistaRepository playerConquistaRepository;

    public List<SaveSlotResponseDTO> listAll(UUID idPlayer) {
        return saveSlotRepository.findAllByIdIdPlayerOrderByIdSlotAsc(idPlayer)
                .stream()
                .map(this::toResponseDTO)
                .toList();
    }

    public SaveSlotResponseDTO find(UUID idPlayer, int slot) throws RegraNegocioException, NaoEncontradoException {
        short slotShort = validarSlot(slot);
        return saveSlotRepository.findById(new SaveSlotId(idPlayer, slotShort))
                .map(this::toResponseDTO)
                .orElseThrow(() -> new NaoEncontradoException(SLOT_NAO_ENCONTRADO));
    }

    @Transactional
    public SaveSlotResponseDTO upsert(UUID idPlayer, int slot, SaveSlotUpsertDTO dto)
            throws RegraNegocioException, NaoEncontradoException {
        short slotShort = validarSlot(slot);

        var player = playerRepository.findById(idPlayer)
                .orElseThrow(() -> new NaoEncontradoException(PLAYER_NAO_ENCONTRADO));

        player.setSaldo(Math.max(0, dto.getSaldo()));
        playerRepository.save(player);

        if (dto.getConquistasDesbloqueadas() != null) {
            for (UUID idConquista : dto.getConquistasDesbloqueadas()) {
                if (idConquista == null) continue;
                PlayerConquistaId pcId = new PlayerConquistaId(idPlayer, idConquista);
                if (playerConquistaRepository.existsById(pcId)) continue;
                ConquistaEntity conquista = conquistaRepository.findById(idConquista).orElse(null);
                if (conquista != null) {
                    playerConquistaRepository.save(PlayerConquistaEntity.builder()
                            .id(pcId)
                            .conquista(conquista)
                            .data(OffsetDateTime.now())
                            .build());
                }
            }
        }

        SaveSlotId id = new SaveSlotId(idPlayer, slotShort);
        SaveSlotEntity entity = saveSlotRepository.findById(id)
                .orElseGet(() -> SaveSlotEntity.builder().id(id).build());

        entity.setPersonagemId(dto.getPersonagemId().trim());
        entity.setSaldo(Math.max(0, dto.getSaldo()));
        entity.setFasesVencidas(Math.max(0, dto.getFasesVencidas()));
        entity.setDiaLabel(dto.getDiaLabel().trim());
        entity.setConcluido(Boolean.TRUE.equals(dto.getConcluido()));
        entity.setEstadoJson(dto.getEstadoJson());
        entity.setAtualizadoEm(OffsetDateTime.now());

        return toResponseDTO(saveSlotRepository.save(entity));
    }

    @Transactional
    public void delete(UUID idPlayer, int slot) throws RegraNegocioException {
        short slotShort = validarSlot(slot);
        SaveSlotId id = new SaveSlotId(idPlayer, slotShort);
        if (saveSlotRepository.existsById(id)) {
            saveSlotRepository.deleteById(id);
        }
    }

    private short validarSlot(int slot) throws RegraNegocioException {
        if (slot < 1 || slot > 3) {
            throw new RegraNegocioException(SLOT_INVALIDO);
        }
        return (short) slot;
    }

    private SaveSlotResponseDTO toResponseDTO(SaveSlotEntity entity) {
        return SaveSlotResponseDTO.builder()
                .slot((int) entity.getId().getSlot())
                .personagemId(entity.getPersonagemId())
                .saldo(entity.getSaldo())
                .fasesVencidas(entity.getFasesVencidas())
                .diaLabel(entity.getDiaLabel())
                .concluido(entity.getConcluido())
                .estadoJson(entity.getEstadoJson())
                .atualizadoEm(entity.getAtualizadoEm())
                .build();
    }

}
