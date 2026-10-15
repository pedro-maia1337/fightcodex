package com.fightcodex.fightcodex.modules.auth.service;

import com.fightcodex.fightcodex.common.exception.CredenciaisInvalidasException;
import com.fightcodex.fightcodex.modules.auth.dto.LoginRequestDTO;
import com.fightcodex.fightcodex.modules.auth.dto.LoginResponseDTO;
import com.fightcodex.fightcodex.modules.player.entity.PlayerEntity;
import com.fightcodex.fightcodex.modules.player.repository.IPlayerRepository;
import com.fightcodex.fightcodex.modules.player.service.PlayerService;
import com.fightcodex.fightcodex.security.JwtService;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class AuthService {

    private static final String CREDENCIAIS_INVALIDAS = "E-mail ou senha inválidos";

    private final IPlayerRepository playerRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public LoginResponseDTO login(LoginRequestDTO login) {
        PlayerEntity player = playerRepository.findByEmail(PlayerService.normalizarEmail(login.getEmail()))
                .orElseThrow(() -> new CredenciaisInvalidasException(CREDENCIAIS_INVALIDAS));

        if (!passwordEncoder.matches(login.getSenha(), player.getSenha())) {
            throw new CredenciaisInvalidasException(CREDENCIAIS_INVALIDAS);
        }

        return LoginResponseDTO.builder().token(jwtService.gerarToken(player.getId())).build();
    }

}
