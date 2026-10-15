package com.fightcodex.fightcodex.modules.auth.controller;

import com.fightcodex.fightcodex.modules.auth.dto.LoginRequestDTO;
import com.fightcodex.fightcodex.modules.auth.dto.LoginResponseDTO;
import com.fightcodex.fightcodex.modules.auth.service.AuthService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@Tag(name = "Auth")
@RestController
@RequestMapping("/v1/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;

    @Operation(summary = "Login: retorna o token JWT")
    @PostMapping("/login")
    @ResponseStatus(HttpStatus.OK)
    public LoginResponseDTO login(@Valid @RequestBody LoginRequestDTO login) {
        return authService.login(login);
    }

}
