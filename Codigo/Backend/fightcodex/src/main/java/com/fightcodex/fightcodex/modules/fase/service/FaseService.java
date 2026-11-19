package com.fightcodex.fightcodex.modules.fase.service;

import com.fightcodex.fightcodex.common.exception.RegraNegocioException;
import com.fightcodex.fightcodex.modules.fase.dto.FaseProgressaoDTO;
import com.fightcodex.fightcodex.modules.fase.entity.FaseEntity;
import com.fightcodex.fightcodex.modules.fase.repository.IFaseRepository;
import com.fightcodex.fightcodex.modules.progresso.entity.ProgressoId;
import com.fightcodex.fightcodex.modules.progresso.repository.IProgressoRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class FaseService {

    private final IFaseRepository faseRepository;
    private final IProgressoRepository progressoRepository;

    public List<FaseProgressaoDTO> progressao(UUID idPlayer) {
        Set<UUID> concluidas = progressoRepository.findAllByIdIdPlayer(idPlayer).stream()
                .map(progresso -> progresso.getId().getIdFase())
                .collect(Collectors.toSet());

        List<FaseProgressaoDTO> fases = new ArrayList<>();
        boolean anteriorConcluida = true;
        for (FaseEntity fase : faseRepository.findAllByOrdemNotNullOrderByOrdemAsc()) {
            boolean concluida = concluidas.contains(fase.getId());
            fases.add(FaseProgressaoDTO.builder()
                    .id(fase.getId())
                    .nome(fase.getNome())
                    .ordem(fase.getOrdem())
                    .concluida(concluida)
                    .desbloqueada(anteriorConcluida)
                    .build());
            anteriorConcluida = concluida;
        }
        return fases;
    }

    public void exigirDesbloqueio(UUID idPlayer, FaseEntity fase) throws RegraNegocioException {
        Integer ordem = fase.getOrdem();
        if (ordem == null || ordem <= 1) return;

        faseRepository.findByOrdem(ordem - 1).ifPresent(anterior -> {
            if (!progressoRepository.existsById(new ProgressoId(idPlayer, anterior.getId()))) {
                throw new RegraNegocioException("A fase \"" + fase.getNome() + "\" ainda está bloqueada: conclua \""
                        + anterior.getNome() + "\" primeiro.");
            }
        });
    }
}
