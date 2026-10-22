package com.fightcodex.fightcodex.modules.player.service;

import com.fightcodex.fightcodex.common.exception.ConflitoException;
import com.fightcodex.fightcodex.common.exception.NaoEncontradoException;
import com.fightcodex.fightcodex.modules.player.dto.PlayerCreateDTO;
import com.fightcodex.fightcodex.modules.player.dto.PlayerResponseDTO;
import com.fightcodex.fightcodex.modules.player.dto.PlayerUpdateDTO;
import com.fightcodex.fightcodex.modules.player.entity.PlayerEntity;
import com.fightcodex.fightcodex.modules.player.repository.IPlayerRepository;
import jakarta.transaction.Transactional;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.util.Locale;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PlayerService {

    private static final String NAO_ENCONTRADO = "Player não encontrado";
    private static final String EMAIL_EM_USO = "Já existe um registro cadastrado com este e-mail.";

    private final IPlayerRepository playerRepository;
    private final PasswordEncoder passwordEncoder;

    public PlayerResponseDTO find(UUID id) throws NaoEncontradoException {
        return toResponseDTO(playerRepository.findById(id)
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO)));
    }

    @Transactional
    public PlayerResponseDTO create(PlayerCreateDTO player) throws ConflitoException {
        String email = normalizarEmail(player.getEmail());

        if (playerRepository.existsByEmail(email)) {
            throw new ConflitoException(EMAIL_EM_USO);
        }

        PlayerEntity created = playerRepository.save(PlayerEntity.builder()
                .nome(player.getNome().trim())
                .email(email)
                .senha(passwordEncoder.encode(player.getSenha()))
                .saldo(0)
                .build());

        return toResponseDTO(created);
    }

    @Transactional
    public PlayerResponseDTO update(PlayerUpdateDTO player, UUID id) throws NaoEncontradoException, ConflitoException {
        PlayerEntity existente = playerRepository.findById(id)
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        String email = normalizarEmail(player.getEmail());

        if (playerRepository.existsByEmailAndIdNot(email, id)) {
            throw new ConflitoException(EMAIL_EM_USO);
        }

        existente.setNome(player.getNome().trim());
        existente.setEmail(email);

        if (StringUtils.hasText(player.getSenha())) {
            existente.setSenha(passwordEncoder.encode(player.getSenha()));
        }

        return toResponseDTO(playerRepository.save(existente));
    }

    @Transactional
    public void delete(UUID id) throws NaoEncontradoException {
        PlayerEntity existente = playerRepository.findById(id)
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        playerRepository.delete(existente);
    }

    public static String normalizarEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private PlayerResponseDTO toResponseDTO(PlayerEntity entidade) {
        return PlayerResponseDTO.builder()
                .id(entidade.getId())
                .nome(entidade.getNome())
                .email(entidade.getEmail())
                .saldo(entidade.getSaldo())
                .build();
    }
}
