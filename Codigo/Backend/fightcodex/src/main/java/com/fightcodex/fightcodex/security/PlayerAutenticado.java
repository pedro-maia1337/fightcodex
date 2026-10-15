package com.fightcodex.fightcodex.security;

import lombok.Getter;

import java.util.UUID;

@Getter
public class PlayerAutenticado {

    private final UUID id;

    public PlayerAutenticado(UUID id) {
        this.id = id;
    }

}
